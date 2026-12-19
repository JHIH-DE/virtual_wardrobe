import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../data/garment_adjustment.dart';
import '../../data/outfit.dart';
import '../../data/outfit_group.dart';
import '../../data/try_on_generation.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/idempotency_key.dart';
import '../utils/debug_log.dart';
import '../utils/signed_url.dart';
import 'api_exception.dart';
import 'base_service.dart';
import 'points_service.dart';

/// [OutfitService.copyTripOutfit]'s reply: the target group as it is now,
/// and which of its versions is the copy.
typedef TripOutfitCopy = ({OutfitGroup group, int createdOutfitId});

/// OutfitGroup + Outfit API. Every outfit lives in a group; `generate`
/// creates and renders in one synchronous call. [getAllOutfitGroups] returns
/// whole groups; [getOutfitsByGarments] a flat list of versions.
///
/// Singleton only for [_groupCache]; every mutation invalidates its group.
class OutfitService with BaseService {
  static final OutfitService _instance = OutfitService._internal();
  static final String _baseUrl = '${AppConfig.fullApiUrl}/outfit';
  static final String _tripPlansUrl = '${AppConfig.fullApiUrl}/trip_plans';
  factory OutfitService() => _instance;
  OutfitService._internal();

  final Map<int, OutfitGroup> _groupCache = {};

  // Trip outfit copies whose outcome isn't known yet, by
  // `trip:tripOutfit:target:content` → their Idempotency-Key and when it
  // was made. Held here rather than on the page, so reopening the trip
  // outfit still replays the same copy.
  final Map<String, ({String key, DateTime createdAt})> _pendingTripCopyKeys =
      {};

  /// How long an unknown copy's key is replayed. The backend replays a key
  /// forever and returns wherever that copy is now, so an old key must not
  /// stand in for a copy made much later.
  static const tripCopyKeyMaxAge = Duration(minutes: 30);

  // Above the backend's worst case: up to 30s of text analysis for an outfit
  // with nothing to copy a name/style from, then the image copy and save.
  static const _tripCopyTimeout = Duration(seconds: 60);

  @visibleForTesting
  DateTime Function() now = DateTime.now;

  static final StreamController<void> _garmentLinkChanges =
      StreamController<void>.broadcast();

  /// Fires after outfits may have gained or lost garments: a render landed
  /// (directly or recovered by key), or an outfit / group was deleted.
  static Stream<void> get garmentLinkChanges => _garmentLinkChanges.stream;

  static final StreamController<int> _outfitImageChanges =
      StreamController<int>.broadcast();

  /// The id of an outfit re-rendered in place (same id, same garments, new
  /// image) — whichever screen asked for it, even one already closed.
  static Stream<int> get outfitImageChanges => _outfitImageChanges.stream;

  static final StreamController<int> _outfitTemperatureChanges =
      StreamController<int>.broadcast();

  /// The id of an outfit whose suitable temperature was just saved.
  static Stream<int> get outfitTemperatureChanges =>
      _outfitTemperatureChanges.stream;

  Future<List<AdjustmentDefinition>> getAdjustmentOptions() async {
    debugLog('--- getAdjustmentOptions ---');
    final uri = Uri.parse('$_baseUrl/adjustment-options');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getAdjustmentOptions');
    final data = envelope['data'];
    if (data is! List) {
      throw Exception('getAdjustmentOptions: response missing options list');
    }
    return [
      for (final d in data)
        if (d is Map<String, dynamic>) AdjustmentDefinition.fromJson(d),
    ];
  }

  Future<int> createGroup({String type = 'general'}) async {
    debugLog('--- createGroup: type=$type ---');
    final uri = Uri.parse(_baseUrl);
    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'type': type}),
          )
          .timeout(const Duration(seconds: 15)),
    );
    final envelope = decodeMap(res, op: 'createGroup');
    final data = envelope['data'];
    final groupId = data is Map<String, dynamic>
        ? (data['group_id'] as num?)?.toInt()
        : null;
    if (groupId == null) {
      throw Exception('createGroup: response missing group_id');
    }
    return groupId;
  }

  /// Every group of [type], walking all pages of [size] (the backend's max
  /// is 100). A failed or malformed page fails the whole call — never a
  /// partial list.
  Future<List<OutfitGroup>> getAllOutfitGroups({
    String type = 'general',
    int size = 100,
    String? sort,
  }) async {
    debugLog('--- getAllOutfitGroups: type=$type size=$size sort=$sort ---');
    // `total` counts groups, empty ones included, so paging compares it
    // with groups seen — not with the outfits returned.
    final groups = <Map<String, dynamic>>[];
    final seenGroupIds = <int>{};
    for (var page = 1; ; page++) {
      final uri = Uri.parse(_baseUrl).replace(
        queryParameters: {
          'type': type,
          'page': '$page',
          'size': '$size',
          'sort': ?sort,
        },
      );
      final res = await withAuth(
        (token) => http
            .get(uri, headers: authHeaders(token))
            .timeout(const Duration(seconds: 15)),
        retryOnTimeout: true,
      );
      final envelope = decodeMap(res, op: 'getAllOutfitGroups');
      final data = envelope['data'];
      final items = data is Map<String, dynamic> ? data['items'] : null;
      if (items is! List) {
        throw Exception('getAllOutfitGroups: response missing items list');
      }

      // Offset paging over `created_at` alone: a group created or deleted
      // mid-walk shifts the pages, so one can repeat on the next page.
      var added = 0;
      for (final group in items.whereType<Map<String, dynamic>>()) {
        final groupId = (group['group_id'] as num?)?.toInt();
        if (groupId != null && !seenGroupIds.add(groupId)) continue;
        groups.add(group);
        added++;
      }

      final rawTotal = (data as Map<String, dynamic>)['total'];
      final total = rawTotal is num && rawTotal >= 0 ? rawTotal.toInt() : null;
      // A page that adds nothing new also stops a backend that ignores
      // `page`, which would otherwise loop forever.
      if (items.length < size ||
          added == 0 ||
          (total != null && groups.length >= total)) {
        break;
      }
      if (page >= _maxOutfitPages) {
        throw Exception('getAllOutfitGroups: more than $_maxOutfitPages pages');
      }
    }

    return [
      for (final group in groups)
        if (OutfitGroup.fromJson(group) case final g when g.versions.isNotEmpty)
          g,
    ];
  }

  /// A runaway backstop (10,000 groups at size 100), not a product limit.
  static const _maxOutfitPages = 100;

  static const _renderTimeout = Duration(seconds: 180);
  static const tryOnProtocolHeader = 'X-Try-On-Protocol';
  static const tryOnProtocolVersion = '2';

  /// Creates and renders in one call (no separate save step). Pass
  /// [groupId] to add a version to an existing group; omit it to create a
  /// new [type] group.
  Future<Outfit> generateOutfit({
    required List<int> garmentIds,
    int? groupId,
    String type = 'general',
    int? backgroundId,
    bool isFavorite = false,
    GarmentAdjustments adjustments = const {},
    String? idempotencyKey,
  }) => _trackTryOn(
    groupId == null ? TryOnMode.newOutfit : TryOnMode.version,
    () => _generateOutfit(
      garmentIds: garmentIds,
      groupId: groupId,
      type: type,
      backgroundId: backgroundId,
      isFavorite: isFavorite,
      adjustments: adjustments,
      idempotencyKey: idempotencyKey,
    ),
  );

  /// [adjustments] holds only the user's explicit picks: the backend applies
  /// its own (combination-dependent) defaults to everything left out.
  Future<Outfit> _generateOutfit({
    required List<int> garmentIds,
    required int? groupId,
    required String type,
    required int? backgroundId,
    required bool isFavorite,
    required GarmentAdjustments adjustments,
    required String? idempotencyKey,
  }) async {
    groupId ??= await createGroup(type: type);
    final adjustmentsJson = garmentAdjustmentsToJson(adjustments);
    debugLog(
      '--- generateOutfit: groupId=$groupId garmentIds=$garmentIds '
      'backgroundId=$backgroundId '
      'adjusted=${adjustmentsJson.map((e) => e['garment_id']).toList()} ---',
    );
    final uri = Uri.parse('$_baseUrl/$groupId/generate');
    final payload = <String, dynamic>{
      'garment_ids': garmentIds,
      'background_id': ?backgroundId,
      'is_favorite': isFavorite,
      if (adjustmentsJson.isNotEmpty) 'garment_adjustments': adjustmentsJson,
    };
    final res = await PointsService.charged(
      feature: ChargedFeature.tryOn,
      () => withAuth(
        (token) => http
            .post(
              uri,
              headers: {
                ..._withIdempotencyKey(authHeaders(token), idempotencyKey),
                // Tells the backend this client recovers lost replies by key
                // and mints a new key after a definitive failure.
                tryOnProtocolHeader: tryOnProtocolVersion,
              },
              body: jsonEncode(payload),
            )
            // Above the backend's worst case (150s AI deadline + saving), so a
            // normal reply isn't mistaken for a lost one.
            .timeout(_renderTimeout),
      ),
    );
    final envelope = decodeMap(res, op: 'generateOutfit');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('generateOutfit: response missing outfit data object');
    }
    _groupCache.remove(groupId);
    _garmentLinkChanges.add(null);
    return Outfit.fromJson(data);
  }

  /// Create Outfit's Manual mode: saves the outfit without a try-on photo
  /// (free; the backend only names and styles it from the garments). Omit
  /// [groupId] to create a new general group, removed again if the outfit
  /// can't be saved into it.
  Future<Outfit> createManualOutfit({
    required List<int> garmentIds,
    int? groupId,
    bool isFavorite = false,
    GarmentAdjustments adjustments = const {},
  }) async {
    final ensureSession = sessionGuard();
    final newGroupId = groupId == null ? await createGroup() : null;
    final targetGroupId = groupId ?? newGroupId!;
    final adjustmentsJson = garmentAdjustmentsToJson(adjustments);
    debugLog(
      '--- createManualOutfit: groupId=$targetGroupId '
      'garmentIds=$garmentIds '
      'adjusted=${adjustmentsJson.map((e) => e['garment_id']).toList()} ---',
    );
    try {
      ensureSession();
      final uri = Uri.parse('$_baseUrl/$targetGroupId/manual');
      final res = await withAuth(
        (token) => http
            .post(
              uri,
              headers: authHeaders(token),
              body: jsonEncode({
                'garment_ids': garmentIds,
                'is_favorite': isFavorite,
                if (adjustmentsJson.isNotEmpty)
                  'garment_adjustments': adjustmentsJson,
              }),
            )
            // Includes one text-only AI analysis.
            .timeout(const Duration(seconds: 60)),
      );
      final envelope = decodeMap(res, op: 'createManualOutfit');
      final data = envelope['data'];
      if (data is! Map<String, dynamic>) {
        throw Exception('createManualOutfit: response missing outfit data');
      }
      _groupCache.remove(targetGroupId);
      _garmentLinkChanges.add(null);
      return Outfit.fromJson(data);
    } on SessionChangedException {
      rethrow;
    } catch (_) {
      // A lost reply may have saved it; free, so dropping it beats a
      // duplicate on retry.
      if (newGroupId != null) unawaited(_deleteGroupQuietly(newGroupId));
      rethrow;
    }
  }

  Future<void> _deleteGroupQuietly(int groupId) async {
    try {
      await deleteGroup(groupId);
    } catch (e) {
      debugLog('couldn\'t remove empty group $groupId: $e');
    }
  }

  /// Re-renders in place (same id and metadata, new image). Omit
  /// [backgroundId] to reuse the current background.
  Future<Outfit> regenerateOutfit(
    int groupId,
    int outfitId, {
    int? backgroundId,
    String? idempotencyKey,
  }) => _trackTryOn(
    TryOnMode.regenerate,
    () => _regenerateOutfit(
      groupId,
      outfitId,
      backgroundId: backgroundId,
      idempotencyKey: idempotencyKey,
    ),
  );

  Future<Outfit> _regenerateOutfit(
    int groupId,
    int outfitId, {
    required int? backgroundId,
    required String? idempotencyKey,
  }) async {
    debugLog(
      '--- regenerateOutfit: groupId=$groupId outfitId=$outfitId '
      'backgroundId=$backgroundId ---',
    );
    final uri = Uri.parse('$_baseUrl/$groupId/$outfitId/regenerate');
    final payload = <String, dynamic>{'background_id': ?backgroundId};
    final res = await PointsService.charged(
      feature: ChargedFeature.tryOn,
      () => withAuth(
        (token) => http
            .post(
              uri,
              headers: _withIdempotencyKey(authHeaders(token), idempotencyKey),
              body: jsonEncode(payload),
            )
            // Above the backend's worst case (150s AI deadline + saving), so a
            // normal reply isn't mistaken for a lost one.
            .timeout(_renderTimeout),
      ),
    );
    final envelope = decodeMap(res, op: 'regenerateOutfit');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('regenerateOutfit: response missing outfit data object');
    }
    _groupCache.remove(groupId);
    _outfitImageChanges.add(outfitId);
    return Outfit.fromJson(data);
  }

  /// A timeout is usually a lost reply, not a failed render — the caller
  /// recovers it by key, so `timeout` is not counted as a failure.
  Future<Outfit> _trackTryOn(
    TryOnMode mode,
    Future<Outfit> Function() render,
  ) async {
    Analytics.tryOnStart(mode);
    try {
      final outfit = await render();
      Analytics.tryOnResult(mode, TryOnStatus.success);
      return outfit;
    } on TimeoutException {
      Analytics.tryOnResult(mode, TryOnStatus.timeout);
      rethrow;
    } catch (e) {
      Analytics.tryOnResult(
        mode,
        e is ApiException && e.statusCode == 402
            ? TryOnStatus.insufficientPoints
            : TryOnStatus.error,
      );
      rethrow;
    }
  }

  /// Status of a generate/regenerate sent with [idempotencyKey], for when its
  /// response never arrived. Throws [ApiException] 404
  /// `TRY_ON_GENERATION_NOT_FOUND` when the request never reached the server.
  Future<TryOnGeneration> getGeneration(String idempotencyKey) async {
    debugLog('--- getGeneration ---');
    final uri = Uri.parse('$_baseUrl/generations/$idempotencyKey');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getGeneration');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getGeneration: response missing data object');
    }
    final generation = TryOnGeneration.fromJson(data);
    final groupId = generation.outfit?.groupId;
    if (groupId != null) {
      _groupCache.remove(groupId);
      _garmentLinkChanges.add(null);
    }
    return generation;
  }

  Future<Outfit> getOutfit(int groupId, int outfitId) async {
    debugLog('--- getOutfit: groupId=$groupId outfitId=$outfitId ---');
    final uri = Uri.parse('$_baseUrl/$groupId/$outfitId');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getOutfit');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getOutfit: response missing outfit data object');
    }
    return Outfit.fromJson(data);
  }

  /// Partial update — null fields are left untouched.
  Future<Outfit> updateOutfit(
    int groupId,
    int outfitId, {
    String? name,
    List<String>? style,
    List<String>? season,
    OutfitTemperatureEdit? suitableTemperature,
  }) async {
    debugLog('--- updateOutfit: groupId=$groupId outfitId=$outfitId ---');
    final uri = Uri.parse('$_baseUrl/$groupId/$outfitId');
    final payload = <String, dynamic>{
      'name': ?name,
      'style': ?style,
      'season': ?season,
      // The backend takes both or neither; two nulls = back to automatic.
      if (suitableTemperature != null) ...{
        'suitable_temp_min_c': suitableTemperature.minC,
        'suitable_temp_max_c': suitableTemperature.maxC,
      },
    };
    final res = await withAuth(
      (token) => http
          .patch(uri, headers: authHeaders(token), body: jsonEncode(payload))
          .timeout(const Duration(seconds: 15)),
    );
    final envelope = decodeMap(res, op: 'updateOutfit');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('updateOutfit: response missing outfit data object');
    }
    _groupCache.remove(groupId);
    if (suitableTemperature != null) _outfitTemperatureChanges.add(outfitId);
    return Outfit.fromJson(data);
  }

  /// Deletes a single outfit; the parent group is untouched even if this
  /// was its last outfit.
  Future<void> deleteOutfit(int groupId, int outfitId) async {
    debugLog('--- deleteOutfit: groupId=$groupId outfitId=$outfitId ---');
    final uri = Uri.parse('$_baseUrl/$groupId/$outfitId');
    final res = await withAuth(
      (token) => http
          .delete(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
    );
    decodeMap(res, op: 'deleteOutfit');
    _groupCache.remove(groupId);
    _garmentLinkChanges.add(null);
  }

  /// [groupId] with every version. Served from [_groupCache] unless an
  /// image URL in it has expired. [forceRefresh] skips the cache, e.g. to see
  /// whether a render that timed out on the client has since landed.
  Future<OutfitGroup> getOutfitGroup(
    int groupId, {
    bool forceRefresh = false,
  }) async {
    final cached = forceRefresh ? null : _groupCache[groupId];
    if (cached != null &&
        !anySignedUrlExpired(cached.versions.map((o) => o.imageUrl))) {
      return cached;
    }

    debugLog('--- getOutfitGroup: groupId=$groupId ---');
    final uri = Uri.parse('$_baseUrl/$groupId');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getOutfitGroup');
    final data = envelope['data'];
    if (data is! Map<String, dynamic> || data['outfits'] is! List) {
      throw Exception('getOutfitGroup: response missing outfits list');
    }
    final group = OutfitGroup.fromJson(data, groupId: groupId);
    _groupCache[groupId] = group;
    return group;
  }

  /// Partial update. [coverOutfitId] is the group's representative in
  /// [getAllOutfitGroups] and must already be rendered.
  Future<void> updateGroup(
    int groupId, {
    String? name,
    int? coverOutfitId,
  }) async {
    debugLog(
      '--- updateGroup: groupId=$groupId name=$name '
      'coverOutfitId=$coverOutfitId ---',
    );
    final uri = Uri.parse('$_baseUrl/$groupId');
    final payload = <String, dynamic>{
      'name': ?name,
      'cover_outfit_id': ?coverOutfitId,
    };
    final res = await withAuth(
      (token) => http
          .patch(uri, headers: authHeaders(token), body: jsonEncode(payload))
          .timeout(const Duration(seconds: 15)),
    );
    decodeMap(res, op: 'updateGroup');
    _groupCache.remove(groupId);
  }

  /// Moves [outfitIds] into the `general` group [targetGroupId]. Ids, images
  /// and pins stay; with [deleteEmptySources] a group left with none is
  /// deleted in the same call. Returns the target group after the move.
  Future<OutfitGroup> moveOutfits(
    int targetGroupId, {
    required List<int> outfitIds,
    bool deleteEmptySources = true,
  }) async {
    debugLog('--- moveOutfits: target=$targetGroupId outfitIds=$outfitIds ---');
    final uri = Uri.parse('$_baseUrl/$targetGroupId/move');
    final moved = outfitIds.toSet();
    final Map<String, dynamic> envelope;
    try {
      final res = await withAuth(
        (token) => http
            .post(
              uri,
              headers: authHeaders(token),
              body: jsonEncode({
                'outfit_ids': outfitIds,
                'delete_empty_sources': deleteEmptySources,
              }),
            )
            .timeout(const Duration(seconds: 15)),
      );
      envelope = decodeMap(res, op: 'moveOutfits');
    } finally {
      // Also after a lost reply: the move may have landed. Daily, pins and
      // garment lists hold each outfit's old group_id.
      _groupCache.remove(targetGroupId);
      _groupCache.removeWhere(
        (_, g) => g.versions.any((o) => moved.contains(o.id)),
      );
      _garmentLinkChanges.add(null);
    }
    final data = envelope['data'];
    if (data is! Map<String, dynamic> || data['outfits'] is! List) {
      throw Exception('moveOutfits: response missing outfits list');
    }
    final group = OutfitGroup.fromJson(data, groupId: targetGroupId);
    _groupCache[targetGroupId] = group;
    return group;
  }

  /// [moveOutfits] into a new group named [name]. It is named before the
  /// move, which only names a target that has no name. Once the move is
  /// sent, the group is dropped again only when the backend refused it
  /// ([isRequestRefused]): after a lost reply or a gateway 5xx the outfit may
  /// already be in it, and deleting the group would delete the outfit.
  Future<OutfitGroup> moveOutfitsToNewGroup(
    List<int> outfitIds, {
    required String name,
  }) async {
    final ensureSession = sessionGuard();
    final groupId = await createGroup();
    try {
      ensureSession();
      await updateGroup(groupId, name: name);
      ensureSession();
    } on SessionChangedException {
      rethrow;
    } catch (_) {
      // Still empty: nothing was moved yet.
      unawaited(_deleteGroupQuietly(groupId));
      rethrow;
    }
    try {
      return await moveOutfits(groupId, outfitIds: outfitIds);
    } on ApiException catch (e) {
      if (isRequestRefused(e)) unawaited(_deleteGroupQuietly(groupId));
      rethrow;
    }
  }

  /// Copies a trip outfit into the user's outfits: a new group when
  /// [targetGroupId] is null, else a new version of that `general` group.
  /// Free; the trip outfit stays as it is. Resending [idempotencyKey] after a
  /// lost reply returns the same copy instead of making a second one.
  Future<TripOutfitCopy> copyTripOutfit(
    int tripId, {
    required int tripOutfitId,
    required int? targetGroupId,
    required String idempotencyKey,
  }) async {
    debugLog(
      '--- copyTripOutfit: tripId=$tripId tripOutfitId=$tripOutfitId '
      'target=$targetGroupId ---',
    );
    final uri = Uri.parse(
      '$_tripPlansUrl/$tripId/outfits/$tripOutfitId/copy-to-outfits',
    );
    final Map<String, dynamic> envelope;
    try {
      final res = await withAuth(
        (token) => http
            .post(
              uri,
              headers: _withIdempotencyKey(authHeaders(token), idempotencyKey),
              body: jsonEncode({'target_group_id': targetGroupId}),
            )
            .timeout(_tripCopyTimeout),
      );
      envelope = decodeMap(res, op: 'copyTripOutfit');
    } finally {
      // Also after a lost reply: the copy may have landed.
      if (targetGroupId != null) _groupCache.remove(targetGroupId);
      _garmentLinkChanges.add(null);
    }
    final data = envelope['data'];
    final createdId = data is Map<String, dynamic>
        ? (data['created_outfit_id'] as num?)?.toInt()
        : null;
    if (data is! Map<String, dynamic> ||
        data['outfits'] is! List ||
        createdId == null) {
      // The copy landed; only its reply is unreadable, so the outcome is
      // unknown rather than refused.
      throw const ApiException(
        statusCode: 200,
        message: 'copyTripOutfit: response missing group or outfit id',
      );
    }
    final group = OutfitGroup.fromJson(data);
    _groupCache[group.groupId] = group;
    return (group: group, createdOutfitId: createdId);
  }

  /// The Idempotency-Key for copying [tripOutfitId] into [targetGroupId]
  /// (null = a new group): the pending one after an unknown outcome, else a
  /// new one. [content] marks what the trip outfit is now (garments, image):
  /// the backend's replay ignores content, so a changed outfit needs a new
  /// key. [forgetTripCopyKey] once the copy lands or is refused.
  String tripCopyKey(
    int tripId, {
    required int tripOutfitId,
    required int? targetGroupId,
    required String content,
  }) {
    final id = _tripCopyId(tripId, tripOutfitId, targetGroupId, content);
    final pending = _pendingTripCopyKeys[id];
    if (pending != null &&
        now().difference(pending.createdAt) < tripCopyKeyMaxAge) {
      return pending.key;
    }
    final key = newIdempotencyKey();
    _pendingTripCopyKeys[id] = (key: key, createdAt: now());
    return key;
  }

  void forgetTripCopyKey(
    int tripId, {
    required int tripOutfitId,
    required int? targetGroupId,
    required String content,
  }) => _pendingTripCopyKeys.remove(
    _tripCopyId(tripId, tripOutfitId, targetGroupId, content),
  );

  static String _tripCopyId(
    int tripId,
    int tripOutfitId,
    int? target,
    String content,
  ) => '$tripId:$tripOutfitId:${target ?? 'new'}:$content';

  /// A move or copy the backend definitely didn't apply: a 4xx, or a 5xx
  /// carrying one of the backend's own business error codes. Not a bare 5xx
  /// (a gateway may answer after it landed), not the backend's catch-all
  /// `INTERNAL_SERVER_ERROR` (it may fail while building the reply, after
  /// the commit), and not an unreadable 2xx reply.
  static bool isRequestRefused(ApiException e) =>
      e.statusCode >= 400 &&
      (e.statusCode < 500 ||
          (e.errorCode != null && e.errorCode != _internalServerError));

  static const _internalServerError = 'INTERNAL_SERVER_ERROR';

  /// Cascades to every outfit (and its images) in the group.
  Future<void> deleteGroup(int groupId) async {
    debugLog('--- deleteGroup: groupId=$groupId ---');
    final uri = Uri.parse('$_baseUrl/$groupId');
    final res = await withAuth(
      (token) => http
          .delete(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
    );
    decodeMap(res, op: 'deleteGroup');
    _groupCache.remove(groupId);
    _garmentLinkChanges.add(null);
  }

  /// Every outfit that contains all of [garmentIds].
  Future<List<Outfit>> getOutfitsByGarments(List<int> garmentIds) async {
    debugLog('--- getOutfitsByGarments: garmentIds=$garmentIds ---');
    final uri = Uri.parse('$_baseUrl/by-garments');
    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'garment_ids': garmentIds}),
          )
          .timeout(const Duration(seconds: 15)),
    );
    final envelope = decodeMap(res, op: 'getOutfitsByGarments');
    final data = envelope['data'];
    if (data is! List) {
      throw Exception('getOutfitsByGarments: response missing list data');
    }
    return data.whereType<Map<String, dynamic>>().map(Outfit.fromJson).toList();
  }

  /// Session boundary only (logout / session expiry), so the next user
  /// can't see the previous user's cached groups.
  void clearGroupCache() => _groupCache.clear();

  /// Session boundary only: a key belongs to the account that sent it.
  void clearPendingTripCopyKeys() => _pendingTripCopyKeys.clear();

  /// Backend dedupe for generate/regenerate retries (same key = same
  /// render); unknown headers are ignored until the backend supports it.
  Map<String, String> _withIdempotencyKey(
    Map<String, String> headers,
    String? key,
  ) => key == null ? headers : {...headers, 'Idempotency-Key': key};
}
