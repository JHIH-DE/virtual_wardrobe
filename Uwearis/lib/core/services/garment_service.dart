import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/http.dart';
import 'package:meta/meta.dart';
import 'package:mime/mime.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/closet_analysis.dart';
import '../../data/garment.dart';
import '../../data/garment_sub_category.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import '../utils/signed_url.dart';
import 'api_exception.dart';
import 'base_service.dart';
import 'outfit_service.dart';
import 'points_service.dart';

/// A garment's original photo: [url] is signed and short-lived; [cacheKey]
/// stays the same while the photo does (null: key the image by its URL).
typedef OriginalPhoto = ({String url, String? cacheKey});

class AnalyzeGarmentResult {
  final Map<String, dynamic> metadata;
  final String? processedImagePath;

  /// Set when the photo is worn and can become a flat-lay (charged): the
  /// backend kept the photo under this token. Ask the user, then
  /// [GarmentService.generateFlatLay] or [GarmentService.discardFlatLay].
  final String? flatLayToken;

  /// Set when the upload wasn't already a cut-out: sent with `complete`, it
  /// keeps this analysis' original photo on the new garment (backend-only).
  /// Missing or expired (~23h) only means the original isn't kept.
  final String? analysisToken;

  const AnalyzeGarmentResult({
    required this.metadata,
    this.processedImagePath,
    this.flatLayToken,
    this.analysisToken,
  });
}

/// A saved garment's re-analysis. [flatLayToken] is set when its original
/// photo is worn: ask, then [GarmentService.generateFlatLay] (which replaces
/// the garment's image) or [GarmentService.discardFlatLay].
typedef ReanalysisResult = ({
  Map<String, dynamic> metadata,
  String? flatLayToken,
});

/// [garment] is set only for a re-analysis token: the garment with its
/// image already replaced by the flat-lay.
typedef FlatLayResult = ({String path, Garment? garment});

/// Non-2xx, non-401 `closet-analysis` response, carrying the backend's
/// `error_code` (e.g. `GARMENT_NOT_FOUND`).
class ClosetAnalysisException implements Exception {
  final String? errorCode;
  final String message;
  const ClosetAnalysisException(this.errorCode, this.message);

  @override
  String toString() => 'ClosetAnalysisException($errorCode, $message)';
}

class GarmentService with BaseService {
  static final GarmentService _instance = GarmentService._internal();
  static final String _baseUrl = '${AppConfig.fullApiUrl}/garments';
  factory GarmentService() => _instance;
  GarmentService._internal();

  final Map<int, Garment> _cache = {};

  static final StreamController<int> _garmentChanges =
      StreamController<int>.broadcast();

  /// The id of a saved garment just edited, deleted or restored. The
  /// backend recalculates the suitable temperature (and daily eligibility)
  /// of every outfit wearing it, so outfit data holding it is stale.
  static Stream<int> get garmentChanges => _garmentChanges.stream;

  void _announceGarmentChange(int garmentId) {
    OutfitService().clearGroupCache();
    _garmentChanges.add(garmentId);
  }

  static final StreamController<int> _garmentAdditions =
      StreamController<int>.broadcast();

  /// The id of a garment just saved to the closet. Separate from
  /// [garmentChanges]: no outfit holds a new garment, so nothing listening
  /// there has anything to re-read.
  static Stream<int> get garmentAdditions => _garmentAdditions.stream;

  static final StreamController<int> _garmentImageChanges =
      StreamController<int>.broadcast();

  /// The id of a saved garment whose image was replaced (a flat-lay). Not
  /// [garmentChanges]: no outfit data depends on a garment's image.
  static Stream<int> get garmentImageChanges => _garmentImageChanges.stream;

  static void announceGarmentImageChange(int garmentId) =>
      _garmentImageChanges.add(garmentId);

  static const String _closetAnalysisKeyPrefix = 'closet_analysis_';
  static String _closetAnalysisKey(int garmentId) =>
      '$_closetAnalysisKeyPrefix$garmentId';

  Future<InitUploadResult> initUpload() async {
    debugLog('--- initUpload ---');
    final uri = Uri.parse('$_baseUrl/init-upload');
    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'content_type': 'image/jpeg'}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    final envelope = decodeMap(res, op: 'initUpload');
    final data = envelope['data'] as Map<String, dynamic>?;

    if (data == null) {
      throw Exception('initUpload: invalid response json');
    }

    return InitUploadResult.fromJson(data);
  }

  /// A new garment's whole upload: [initUpload] → PUT of [localPath] to the
  /// signed URL → [completeUpload] of what [describe] builds from the init
  /// result (read once the PUT is done). All of it belongs to the session it
  /// started in: once that has ended, no further step is sent (above all no
  /// `complete` under the next account's token with this one's object) and
  /// it throws [SessionChangedException]. A PUT already under way can't be
  /// stopped.
  Future<Garment> uploadNewGarment(
    String localPath, {
    required (Garment, Map<String, dynamic>) Function(InitUploadResult init)
    describe,
    String? analysisToken,
  }) async {
    final ensureSession = sessionGuard();
    final init = await initUpload();
    ensureSession();
    await putJpegToSignedUrl(init.uploadUrl, localPath);
    ensureSession();
    final (garment, metadata) = describe(init);
    return completeUpload(garment, metadata, analysisToken: analysisToken);
  }

  Future<Garment> completeUpload(
    Garment garment,
    Map<String, dynamic>? metaData, {
    String? analysisToken,
  }) async {
    debugLog('--- completeUpload ---');
    final uri = Uri.parse('$_baseUrl/complete');

    // Send analyze-instant's whole (user-edited) metadata map: any field
    // left out of `metadata` is stored as null.
    final payload = <String, dynamic>{
      'name': garment.name,
      'category': garment.category.apiValue,
      'sub_category': garment.subCategory,
      // Sent only when picked: it then decides the L2. Left out, the
      // backend keeps `metadata.style` if it's under `sub_category`.
      if (garment.style != null) 'style': garment.style,
      'object_name': garment.objectName,
      'brand': garment.brand,
      'color': garment.color,
      'price': garment.price,
      'purchase_date': garment.purchaseDateApiValue,
      'is_owned': garment.isOwned,
      'metadata': metaData,
      'analysis_token': ?analysisToken,
    };

    final res = await withAuth(
      (token) => http
          .post(uri, headers: authHeaders(token), body: jsonEncode(payload))
          // Longer than the other CRUD calls: `complete` re-downloads the
          // upload and re-runs background removal server-side.
          .timeout(const Duration(seconds: 30)),
    );

    final envelope = decodeMap(res, op: 'completeUpload');
    final data = envelope['data'] as Map<String, dynamic>?;

    if (data == null) {
      throw Exception('completeUpload: response missing data');
    }
    Analytics.garmentAdded();
    final added = Garment.fromJson(data);
    if (added.id case final id?) _garmentAdditions.add(id);
    return added;
  }

  /// The whole closet, walking every page. Includes soft-deleted garments
  /// so an outfit referencing one can still resolve it; browse/pick screens
  /// must filter through [ActiveGarmentsX.active] themselves.
  Future<List<Garment>> getGarments() async {
    debugLog('--- getGarments ---');
    const pageSize = 100; // backend's documented max `size`
    final garments = <Garment>[];
    var page = 1;

    while (true) {
      final uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'page': '$page',
          'size': '$pageSize',
          'include_deleted': 'true',
        },
      );
      final res = await withAuth(
        (token) => http
            .get(uri, headers: authHeaders(token))
            .timeout(const Duration(seconds: 15)),
        retryOnTimeout: true,
      );
      final envelope = decodeMap(res, op: 'getGarments');
      final data = envelope['data'] as Map<String, dynamic>?;
      final items = data?['items'];
      if (items is! List) {
        throw Exception('getGarments: response missing items list');
      }

      garments.addAll(
        items.whereType<Map<String, dynamic>>().map(Garment.fromJson),
      );

      final total = (data?['total'] as num?)?.toInt() ?? garments.length;
      if (items.length < pageSize || garments.length >= total) break;
      page++;
    }

    for (final g in garments) {
      if (g.id != null) _cache[g.id!] = g;
    }
    return garments;
  }

  // Original photos already signed in this session, so reopening one skips
  // the request.
  final Map<int, ({OriginalPhoto photo, DateTime? expiresAt})> _originalPhotos =
      {};

  /// A still-valid photo from an earlier [getOriginalPhoto], or null.
  OriginalPhoto? cachedOriginalPhoto(int garmentId) {
    final cached = _originalPhotos[garmentId];
    if (cached == null) return null;
    final expiresAt = cached.expiresAt;
    final expired = expiresAt != null
        ? DateTime.now().isAfter(expiresAt.subtract(const Duration(minutes: 1)))
        : isSignedUrlExpired(cached.photo.url);
    if (expired) {
      _originalPhotos.remove(garmentId);
      return null;
    }
    return cached.photo;
  }

  /// The photo [garmentId] was first analyzed from (`Garment.hasOriginalPhoto`):
  /// a short-lived signed URL plus the backend's cache key. 404
  /// `GARMENT_ORIGINAL_NOT_FOUND` when it has none. [refresh] skips a cached
  /// URL (one that failed to load).
  Future<OriginalPhoto> getOriginalPhoto(
    int garmentId, {
    bool refresh = false,
  }) async {
    if (!refresh) {
      final cached = cachedOriginalPhoto(garmentId);
      if (cached != null) return cached;
    }
    debugLog('--- getOriginalPhoto: $garmentId ---');
    final uri = Uri.parse('$_baseUrl/$garmentId/original-photo');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getOriginalPhoto');
    final data = envelope['data'];
    final url = data is Map<String, dynamic> ? data['url'] : null;
    if (data is! Map<String, dynamic> || url is! String || url.isEmpty) {
      throw Exception('getOriginalPhoto: response missing url');
    }
    final cacheKey = data['cache_key'];
    final photo = (url: url, cacheKey: cacheKey is String ? cacheKey : null);
    _originalPhotos[garmentId] = (
      photo: photo,
      expiresAt: DateTime.tryParse(data['expires_at']?.toString() ?? ''),
    );
    return photo;
  }

  /// Without [includeDeleted], a soft-deleted id 404s like a nonexistent
  /// one — pass it when the id may be stale (e.g. an outfit's garment_ids).
  /// [refresh] skips the cache (the backend changed it behind our back).
  Future<Garment> getGarment(
    int garmentId, {
    bool includeDeleted = false,
    bool refresh = false,
  }) async {
    final cached = refresh ? null : _cache[garmentId];
    if (cached != null) {
      final url = cached.imageUrl;
      final stale = url != null && url.isNotEmpty && isSignedUrlExpired(url);
      if (!stale) return cached;
    }

    debugLog('--- getGarment: $garmentId  ---');
    final uri = Uri.parse('$_baseUrl/$garmentId').replace(
      queryParameters: includeDeleted ? {'include_deleted': 'true'} : null,
    );
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getGarment');
    final data = envelope['data'] as Map<String, dynamic>?;

    if (data == null) {
      throw Exception('getGarment: response missing data');
    }

    final garment = Garment.fromJson(data);
    _cache[garmentId] = garment;
    return garment;
  }

  Future<void> deleteGarment(int garmentId) async {
    debugLog('--- deleteGarment: $garmentId ---');
    await deleteIdempotent(
      Uri.parse('$_baseUrl/$garmentId'),
      op: 'deleteGarment',
    );
    _cache.remove(garmentId);
    _announceGarmentChange(garmentId);
    await _removeClosetAnalysisCache(garmentId);
  }

  Future<Garment> updateGarment(Garment garment) async {
    debugLog('--- updateGarment ---');
    if (garment.id == null) throw Exception('updateGarment: missing id');
    final uri = Uri.parse('$_baseUrl/${garment.id}');
    final res = await withAuth(
      (token) => http
          .patch(
            uri,
            headers: authHeaders(token),
            body: jsonEncode(_patchPayload(garment)),
          )
          .timeout(const Duration(seconds: 15)),
    );

    final envelope = decodeMap(res, op: 'updateGarment');
    final data = envelope['data'] as Map<String, dynamic>?;
    if (data == null) throw Exception('updateGarment: response missing data');

    final updated = Garment.fromJson(data);
    if (updated.id != null) _cache[updated.id!] = updated;
    _announceGarmentChange(garment.id!);
    return updated;
  }

  /// Only PATCH-editable fields (`object_name` / `image_url` are rejected
  /// with `FIELD_NOT_EDITABLE`).
  ///
  /// fit / silhouette / sleeve_length / closure / crop_length are sent only for a
  /// category they apply to (the backend clears them on a category change).
  /// PATCH validates them strictly (400 `INVALID_GARMENT_ATTRIBUTE`), so `""`
  /// goes as `null`; `crop_length` isn't nullable, so it's sent only with a value.
  static Map<String, dynamic> _patchPayload(Garment garment) {
    String? valueOrNull(String? v) => (v == null || v.isEmpty) ? null : v;
    final category = garment.category;
    final cropLength = valueOrNull(garment.cropLength);
    return {
      'name': garment.name,
      'category': category.apiValue,
      'sub_category': garment.subCategory,
      // null clears only the L3; a value also decides the L2.
      'style': garment.style,
      'brand': garment.brand,
      'color': garment.color,
      'price': garment.price?.round(),
      'purchase_date': garment.purchaseDateApiValue,
      'is_owned': garment.isOwned,
      if (garment.thickness > 0) 'thickness': garment.thickness,
      if (garment.formality > 0) 'formality': garment.formality,
      if (garmentFitCategories.contains(category)) ...{
        'fit': valueOrNull(garment.fit),
        'silhouette': valueOrNull(garment.silhouette),
      },
      if (garmentSleeveLengthCategories.contains(category))
        'sleeve_length': valueOrNull(garment.sleeveLength),
      if (garmentClosureCategories.contains(category))
        'closure': valueOrNull(garment.closure),
      if (garmentCropLengthCategories.contains(category) && cropLength != null)
        'crop_length': cropLength,
      // Only a bag may carry it (400 otherwise); the backend clears it when
      // the garment stops being one.
      if (garment.isBag && garment.bagDetails != null)
        'bag_details': garment.bagDetails!.toJson(),
      // Tops only (400 otherwise); merged field by field, and cleared by the
      // backend when the garment stops being a top.
      if (category == GarmentCategory.top && garment.topDetails != null)
        'top_details': garment.topDetails!.toJson(),
    };
  }

  /// Hides or shows a garment in My Closet; the backend also stops picking a
  /// hidden one (and outfits holding it) on its own.
  Future<Garment> setHidden(int garmentId, {required bool isHidden}) async {
    debugLog('--- setHidden: $garmentId isHidden=$isHidden ---');
    final uri = Uri.parse('$_baseUrl/$garmentId');
    final res = await withAuth(
      (token) => http
          .patch(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'is_hidden': isHidden}),
          )
          .timeout(const Duration(seconds: 15)),
    );
    final envelope = decodeMap(res, op: 'setHidden');
    final data = envelope['data'] as Map<String, dynamic>?;
    if (data == null) throw Exception('setHidden: response missing data');

    final updated = Garment.fromJson(data);
    _cache[garmentId] = updated;
    _announceGarmentChange(garmentId);
    return updated;
  }

  /// Un-deletes a soft-deleted garment.
  Future<Garment> restoreGarment(int garmentId) async {
    debugLog('--- restoreGarment: $garmentId ---');
    final uri = Uri.parse('$_baseUrl/$garmentId');
    final res = await withAuth(
      (token) => http
          .patch(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'is_deleted': false}),
          )
          .timeout(const Duration(seconds: 15)),
    );
    final envelope = decodeMap(res, op: 'restoreGarment');
    final data = envelope['data'] as Map<String, dynamic>?;
    if (data == null) throw Exception('restoreGarment: response missing data');

    final restored = Garment.fromJson(data);
    _cache[garmentId] = restored;
    _announceGarmentChange(garmentId);
    return restored;
  }

  Future<AnalyzeGarmentResult> analyzeGarment(String localPath) async {
    debugLog('--- analyzeGarment ---');
    final mimeType = lookupMimeType(localPath) ?? 'image/jpeg';
    final data = await _analyzeInstant(
      () => http.MultipartFile.fromPath(
        'file',
        localPath,
        contentType: MediaType.parse(mimeType),
      ),
    );
    final metadata = (data['metadata'] as Map<String, dynamic>?) ?? {};

    final token = data['flat_lay_token'];
    final analysisToken = data['analysis_token'];
    return AnalyzeGarmentResult(
      metadata: metadata,
      processedImagePath: await _writeProcessedImage(
        data['processed_image_base64'],
      ),
      flatLayToken: data['flat_lay_available'] == true && token is String
          ? token
          : null,
      analysisToken: analysisToken is String ? analysisToken : null,
    );
  }

  Future<String?> _writeProcessedImage(Object? base64Str) async {
    if (base64Str is! String || base64Str.isEmpty) return null;
    final bytes = base64Decode(base64Str);
    final tempDir = await getTemporaryDirectory();
    final file = File(
      '${tempDir.path}/processed_${DateTime.now().millisecondsSinceEpoch}.webp',
    );
    await file.writeAsBytes(bytes);
    return file.path;
  }

  /// Turns the photo kept under [token] into a flat-lay (charged) and returns
  /// the local path of the cut-out. A re-analysis token also replaces its
  /// garment's image; the updated garment comes back and is cached. The backend charges a token at most once
  /// and replays a finished result, so a lost reply (timeout, dropped
  /// connection) or a 409 `FLAT_LAY_IN_PROGRESS` is retried with the same
  /// token; anything else is thrown. Bound to the session it started in.
  Future<FlatLayResult> generateFlatLay(String token) async {
    debugLog('--- generateFlatLay ---');
    final ensureSession = sessionGuard();
    final uri = Uri.parse('$_baseUrl/flat-lay/${Uri.encodeComponent(token)}');
    final deadline = DateTime.now().add(_flatLayRetryWindow);
    while (true) {
      ensureSession();
      try {
        final res = await PointsService.charged(
          feature: ChargedFeature.flatLay,
          () => withAuth(
            (token) => http
                .post(uri, headers: authHeaders(token))
                // Backend: 60s render + 8s finish; the headroom lets its own
                // error arrive first.
                .timeout(const Duration(seconds: 90)),
          ),
        );
        final data = decodeMap(res, op: 'generateFlatLay')['data'];
        final map = data is Map<String, dynamic> ? data : null;
        final path = await _writeProcessedImage(map?['processed_image_base64']);
        if (path == null) throw Exception('generateFlatLay: no image');
        final garmentJson = map?['garment'];
        final garment = garmentJson is Map<String, dynamic>
            ? Garment.fromJson(garmentJson)
            : null;
        if (garment?.id != null) _cache[garment!.id!] = garment;
        return (path: path, garment: garment);
      } on ApiException catch (e) {
        if (e.statusCode != 409 ||
            e.errorCode != flatLayInProgressErrorCode ||
            DateTime.now().isAfter(deadline)) {
          rethrow;
        }
        await Future<void>.delayed(flatLayRetryDelay);
      } on TimeoutException {
        if (DateTime.now().isAfter(deadline)) rethrow;
      } on http.ClientException {
        if (DateTime.now().isAfter(deadline)) rethrow;
      } on SocketException {
        if (DateTime.now().isAfter(deadline)) rethrow;
      }
    }
  }

  /// The user kept the original photo: the backend deletes the one it kept.
  /// Already gone counts as done.
  Future<void> discardFlatLay(String token) async {
    debugLog('--- discardFlatLay ---');
    await deleteIdempotent(
      Uri.parse('$_baseUrl/flat-lay/${Uri.encodeComponent(token)}'),
      op: 'discardFlatLay',
      goneErrorCode: 'FLAT_LAY_REQUEST_NOT_FOUND',
    );
  }

  static const flatLayInProgressErrorCode = 'FLAT_LAY_IN_PROGRESS';
  static const _flatLayRetryWindow = Duration(minutes: 3);
  @visibleForTesting
  static Duration flatLayRetryDelay = const Duration(seconds: 3);

  /// The fixed sub-category lists, labelled in the profile's locale. By
  /// default filtered by the profile's gender (no skirts or dresses for
  /// `Male`) — for the picker; [allGenders] returns every value — for
  /// labelling stored garments, which may hold any of them.
  Future<SubCategoryCatalog> getSubCategories({bool allGenders = false}) async {
    debugLog('--- getSubCategories: allGenders=$allGenders ---');
    final uri = Uri.parse(
      '$_baseUrl/sub-categories',
    ).replace(queryParameters: allGenders ? const {'gender': 'all'} : null);
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final data = decodeMap(res, op: 'getSubCategories')['data'];
    if (data is! List) {
      throw Exception('getSubCategories: response missing category list');
    }
    return SubCategoryCatalog.fromJson(data);
  }

  /// Re-analyzes a saved garment (free); the garment itself is unchanged
  /// here, but a returned [ReanalysisResult.flatLayToken] can lead to
  /// [generateFlatLay] replacing its image. With a kept original photo the
  /// backend analyzes that one; otherwise this downloads the garment's
  /// current photo and sends it to analyze-instant. All of it belongs to the
  /// session it started in: once that has ended, nothing more is sent (the
  /// next account's data isn't this flow's) and it throws
  /// [SessionChangedException].
  Future<ReanalysisResult> reanalyzeGarment(int garmentId) async {
    final ensureSession = sessionGuard();
    final garment = await getGarment(garmentId);
    debugLog('--- reanalyzeGarment: $garmentId ---');
    // The backend refuses a hidden garment's original; its current photo
    // still works.
    if (garment.hasOriginalPhoto && !garment.isDeleted) {
      ensureSession();
      final fromOriginal = await _reanalyzeOriginal(garmentId);
      if (fromOriginal != null) return fromOriginal;
    }
    final imageUrl = garment.imageUrl;
    if (imageUrl == null || imageUrl.isEmpty) {
      throw Exception('reanalyzeGarment: garment has no image');
    }
    ensureSession();
    final imageRes = await http
        .get(Uri.parse(imageUrl))
        .timeout(const Duration(seconds: 30));
    if (imageRes.statusCode != 200) {
      throw Exception(
        'reanalyzeGarment: image download failed (${imageRes.statusCode})',
      );
    }
    final bytes = imageRes.bodyBytes;
    final mimeType =
        lookupMimeType('', headerBytes: bytes) ??
        imageRes.headers['content-type'] ??
        'image/jpeg';
    ensureSession();
    final data = await _analyzeInstant(
      () async => http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: 'garment.${extensionFromMime(mimeType) ?? 'jpg'}',
        contentType: MediaType.parse(mimeType),
      ),
    );
    return (
      metadata: (data['metadata'] as Map<String, dynamic>?) ?? {},
      flatLayToken: null,
    );
  }

  /// Null when the original is gone after all, or the backend predates this
  /// endpoint (404 without a code, 405): the caller falls back to the
  /// current photo.
  Future<ReanalysisResult?> _reanalyzeOriginal(int garmentId) async {
    final uri = Uri.parse('$_baseUrl/$garmentId/reanalyze');
    final res = await PointsService.charged(
      feature: ChargedFeature.garmentAnalysis,
      () => withAuth(
        (token) => http
            .post(uri, headers: authHeaders(token))
            // Backend caps analysis at 100s (AI_ANALYSIS_TIMEOUT).
            .timeout(const Duration(seconds: 110)),
      ),
    );
    final Map<String, dynamic> envelope;
    try {
      envelope = decodeMap(res, op: 'reanalyzeGarment');
    } on ApiException catch (e) {
      final noOriginal =
          e.statusCode == 404 &&
          (e.errorCode == null || e.errorCode == originalNotFoundErrorCode);
      if (noOriginal || e.statusCode == 405) return null;
      rethrow;
    }
    final data = (envelope['data'] as Map<String, dynamic>?) ?? {};
    final token = data['flat_lay_token'];
    return (
      metadata: (data['metadata'] as Map<String, dynamic>?) ?? {},
      flatLayToken: data['flat_lay_available'] == true && token is String
          ? token
          : null,
    );
  }

  static const originalNotFoundErrorCode = 'GARMENT_ORIGINAL_NOT_FOUND';

  /// [buildFile] runs per attempt: a MultipartFile can be sent only once,
  /// and [withAuth] may retry after a token refresh.
  Future<Map<String, dynamic>> _analyzeInstant(
    Future<http.MultipartFile> Function() buildFile,
  ) async {
    final uri = Uri.parse('$_baseUrl/analyze-instant');
    final res = await PointsService.charged(
      feature: ChargedFeature.garmentAnalysis,
      () => withAuth((token) async {
        final request = http.MultipartRequest('POST', uri);
        request.headers['Authorization'] = 'Bearer $token';
        request.files.add(await buildFile());
        // Backend caps analysis at 100s (AI_ANALYSIS_TIMEOUT); the headroom
        // lets the server's own error arrive before a client timeout.
        final streamedRes = await request.send().timeout(
          const Duration(seconds: 110),
        );
        return http.Response.fromStream(streamedRes);
      }),
    );
    final envelope = decodeMap(res, op: 'analyzeInstantGarment');
    return (envelope['data'] as Map<String, dynamic>?) ?? {};
  }

  Map<String, dynamic> _decodeClosetAnalysis(
    http.Response res, {
    required String op,
  }) {
    throwIfAuthExpired(res);
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ClosetAnalysisException(null, '$op: invalid response');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ClosetAnalysisException(
        body['error_code'] as String?,
        (body['message'] as String?) ?? '$op failed (${res.statusCode})',
      );
    }
    return body;
  }

  /// AI closet analysis. With [garmentId], analyzes a saved garment and
  /// caches the result. Without it, [fields] describes an unsaved garment
  /// (`category` required, else 422); the target comes back as
  /// `garment_id: 0`, `image_url: ""` and isn't cached.
  ///
  /// Always hits the network; a failure leaves the cache untouched.
  /// [locale] is the backend locale the titles were asked in (the cache
  /// keeps it, see [cachedClosetAnalysis]).
  Future<ClosetAnalysis> closetAnalysis(
    int? garmentId, {
    Map<String, dynamic>? fields,
    required String locale,
  }) async {
    debugLog('--- closetAnalysis: $garmentId ---');
    final uri = Uri.parse('$_baseUrl/closet-analysis');
    final res = await PointsService.charged(
      feature: ChargedFeature.closetAnalysis,
      () => withAuth(
        (token) => http
            .post(
              uri,
              headers: authHeaders(token),
              body: jsonEncode(
                garmentId != null ? {'garment_id': garmentId} : {...?fields},
              ),
            )
            .timeout(const Duration(seconds: 45)),
      ),
    );
    final data = _decodeClosetAnalysis(res, op: 'closetAnalysis')['data'];
    if (data is! Map<String, dynamic>) {
      throw const ClosetAnalysisException(
        null,
        'closetAnalysis: response missing data',
      );
    }
    final result = ClosetAnalysis.fromJson(data);
    if (garmentId != null) {
      await _saveClosetAnalysisCache(garmentId, result, locale);
    }
    return result;
  }

  /// Writes a result the caller already has (a promoted Add-mode preview,
  /// or one with refreshed image URLs). A preview's sentinel target entries
  /// must be re-pointed at [garmentId] first.
  Future<void> cacheClosetAnalysis(
    int garmentId,
    ClosetAnalysis analysis, {
    required String locale,
  }) {
    return _saveClosetAnalysisCache(garmentId, analysis, locale);
  }

  Future<void> _saveClosetAnalysisCache(
    int garmentId,
    ClosetAnalysis analysis,
    String locale,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _closetAnalysisKey(garmentId),
        jsonEncode({
          'analysis': analysis.toJson(),
          'analyzed_at': DateTime.now().toIso8601String(),
          'locale': locale,
        }),
      );
    } catch (e) {
      // Not fatal — the caller already has the result.
      debugLog('closetAnalysis: failed to persist cache for $garmentId: $e');
    }
  }

  /// Last persisted [closetAnalysis] result for [garmentId]. Deliberately no
  /// TTL — re-analyzing is the user's call; cleared only by [deleteGarment]
  /// or [clearClosetAnalysisCache]. Idea titles saved in another [locale]
  /// (or before the locale was kept) are dropped.
  Future<ClosetAnalysis?> cachedClosetAnalysis(
    int garmentId, {
    required String locale,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_closetAnalysisKey(garmentId));
      if (raw == null) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final analysisJson = decoded['analysis'] as Map<String, dynamic>?;
      if (analysisJson == null) return null;
      final analysis = ClosetAnalysis.fromJson(analysisJson);
      return decoded['locale'] == locale
          ? analysis
          : analysis.withoutIdeaTitles();
    } catch (e) {
      debugLog('closetAnalysis: failed to read cache for $garmentId: $e');
      return null;
    }
  }

  Future<void> _removeClosetAnalysisCache(int garmentId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_closetAnalysisKey(garmentId));
    } catch (e) {
      debugLog('closetAnalysis: failed to remove cache for $garmentId: $e');
    }
  }

  /// Called at session end: keys aren't scoped by user (there's no local
  /// user id), so another user on the device would otherwise see these.
  Future<void> clearClosetAnalysisCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where(
        (k) => k.startsWith(_closetAnalysisKeyPrefix),
      );
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (e) {
      debugLog('closetAnalysis: failed to clear cache: $e');
    }
  }

  /// Session-end only, so the next user can't hit the previous user's
  /// cached copies.
  void clearGarmentCache() {
    _cache.clear();
    _originalPhotos.clear();
  }
}
