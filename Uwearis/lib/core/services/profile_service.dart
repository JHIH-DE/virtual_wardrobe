import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/profile_data.dart';
import '../../data/style_profile.dart';
import '../../data/style_taste.dart';
import '../../data/user_profile.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import 'base_service.dart';
import 'points_service.dart';

class ProfileService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/users/me';
  static final String _avatarUrl = '$_baseUrl/avatar';
  static final String _bodyRefUrl = '$_baseUrl/body-reference';
  static final String _faceRefUrl = '$_baseUrl/face-reference';
  static final String _baseModelUrl = '$_baseUrl/base-model';
  static final String _styleTasteUrl = '$_baseUrl/style_taste';
  static final String _styleProfileUrl = '$_baseUrl/style_profile';

  static const _quick = Duration(seconds: 15);
  // Long enough for the AI analysis the backend may run on this GET. A GET
  // sent while one is still running waits for it on the backend instead of
  // starting another.
  static const _styleTasteTimeout = Duration(seconds: 60);
  // `complete` runs server-side background removal.
  static const _completeTimeout = Duration(seconds: 60);
  // Synchronous AI generation; the API doc asks for at least 120s.
  static const _generateTimeout = Duration(seconds: 120);

  static final StreamController<void> _temperatureOffsetChanges =
      StreamController<void>.broadcast();

  /// Fires after the account's temperature offset was saved: the backend
  /// now judges every outfit against a different felt temperature.
  static Stream<void> get temperatureOffsetChanges =>
      _temperatureOffsetChanges.stream;

  /// `data`, or the whole body for an un-enveloped response.
  Map<String, dynamic> _data(Map<String, dynamic> envelope) =>
      (envelope['data'] as Map<String, dynamic>?) ?? envelope;

  /// Profile plus the reference-photo and base-model signed URLs, from one
  /// request. A URL can still point at a deleted object; that surfaces as an
  /// image load error, not here.
  Future<ProfileData> getMyProfileData() async {
    debugLog('--- getMyProfileData ---');
    final res = await withAuth(
      (token) => http
          .get(Uri.parse(_baseUrl), headers: authHeaders(token))
          .timeout(_quick),
    );
    final data = _data(decodeMap(res, op: 'getMyProfileData'));
    return ProfileData(
      profile: UserProfile.fromJson(data),
      bodyRefUrl: data['body_reference_object_url']?.toString(),
      faceRefUrl: data['face_reference_object_url']?.toString(),
      baseModelUrl: data['base_model_object_url']?.toString(),
      bodyRefCacheKey: data['body_reference_cache_key']?.toString(),
      faceRefCacheKey: data['face_reference_cache_key']?.toString(),
      baseModelCacheKey: data['base_model_cache_key']?.toString(),
      baseModelFreeAvailable: data['base_model_free_available'] == true,
    );
  }

  // ---- signed-URL upload flow, shared by avatar / body-ref / face-ref ----

  Future<InitUploadResult> _refInitUpload(
    String baseUrl, {
    required String op,
  }) async {
    debugLog('--- $op ---');
    final res = await withAuth(
      (token) => http
          .post(
            Uri.parse('$baseUrl/init-upload'),
            headers: authHeaders(token),
            body: jsonEncode({'content_type': 'image/jpeg'}),
          )
          .timeout(_quick),
    );
    return InitUploadResult.fromJson(_data(decodeMap(res, op: op)));
  }

  Future<UploadedImage> _refComplete(
    String baseUrl,
    String objectName, {
    required String op,
  }) async {
    debugLog('--- $op ---');
    final res = await withAuth(
      (token) => http
          .post(
            Uri.parse('$baseUrl/complete'),
            headers: authHeaders(token),
            body: jsonEncode({'object_name': objectName}),
          )
          .timeout(_completeTimeout),
    );
    final data = _data(decodeMap(res, op: op));
    final url = data['object_url']?.toString();
    if (url == null) {
      throw Exception('$op: response missing object_url');
    }
    return UploadedImage(
      url: url,
      cacheKey: data['object_cache_key']?.toString(),
    );
  }

  /// init-upload → PUT to signed URL → complete; returns the new signed URL
  /// plus its cache key. All of it belongs to the session it started in:
  /// once that has ended, no further step is sent (above all no `complete`
  /// under the next account's token with this one's object) and it throws
  /// [SessionChangedException]. A PUT already under way can't be stopped.
  Future<UploadedImage> _uploadRef(
    String baseUrl,
    String localPath, {
    required String opPrefix,
  }) async {
    final ensureSession = sessionGuard();
    final init = await _refInitUpload(baseUrl, op: '${opPrefix}InitUpload');
    ensureSession();
    await putJpegToSignedUrl(init.uploadUrl, localPath);
    ensureSession();
    return _refComplete(baseUrl, init.objectName, op: '${opPrefix}Complete');
  }

  Future<UploadedImage> uploadAvatar(String localPath) =>
      _uploadRef(_avatarUrl, localPath, opPrefix: 'avatar');

  Future<UploadedImage> uploadBodyRef(String localPath) =>
      _uploadRef(_bodyRefUrl, localPath, opPrefix: 'bodyRef');

  Future<UploadedImage> uploadFaceRef(String localPath) =>
      _uploadRef(_faceRefUrl, localPath, opPrefix: 'faceRef');

  /// Also deletes the server-processed variant; 404 counts as success.
  Future<void> _deleteRef(String baseUrl, {required String op}) async {
    debugLog('--- $op ---');
    await deleteIdempotent(Uri.parse(baseUrl), op: op);
  }

  /// The existing base model is kept: try-on requires one.
  Future<void> deleteBodyRef() => _deleteRef(_bodyRefUrl, op: 'deleteBodyRef');

  /// Keeps the base model, like [deleteBodyRef].
  Future<void> deleteFaceRef() => _deleteRef(_faceRefUrl, op: 'deleteFaceRef');

  /// Generates from the body reference (required) and face reference
  /// (optional); uploads don't trigger it. A failure keeps the previous
  /// model and refunds whichever [mode] paid for it.
  Future<GeneratedBaseModel> generateBaseModel({
    required BaseModelGenerationMode mode,
  }) async {
    debugLog('--- generateBaseModel: mode=${mode.apiValue} ---');
    final res = await PointsService.charged(
      feature: ChargedFeature.baseModel,
      () => withAuth(
        (token) => http
            .post(
              Uri.parse('$_baseModelUrl/generate'),
              headers: authHeaders(token),
              body: jsonEncode({'mode': mode.apiValue}),
            )
            .timeout(_generateTimeout),
      ),
    );
    final data = _data(decodeMap(res, op: 'generateBaseModel'));
    final url = data['object_url']?.toString();
    if (url == null) {
      throw Exception('generateBaseModel: response missing object_url');
    }
    Analytics.baseModelCreated();
    return GeneratedBaseModel(
      image: UploadedImage(
        url: url,
        cacheKey: data['object_cache_key']?.toString(),
      ),
      freeAvailable: data['free_available'] == true,
    );
  }

  // ---- image reads (a 404 means "not set yet", not an error) ----

  /// The photos have no GET of their own; re-signs via the profile response.
  Future<String?> _profileImageField(String key, {required String op}) async {
    debugLog('--- $op ---');
    final res = await withAuth(
      (token) => http
          .get(Uri.parse(_baseUrl), headers: authHeaders(token))
          .timeout(_quick),
    );
    if (res.statusCode == 404) return null;
    return _data(decodeMap(res, op: op))[key]?.toString();
  }

  Future<String?> getMyAvatar() =>
      _profileImageField('avatar_object_url', op: 'getMyAvatar');

  Future<String?> getBodyRef() =>
      _profileImageField('body_reference_object_url', op: 'getBodyRef');

  Future<String?> getFaceReference() =>
      _profileImageField('face_reference_object_url', op: 'getFaceReference');

  Future<String?> getBaseModel() =>
      _profileImageField('base_model_object_url', op: 'getBaseModel');

  /// `status` is `"learning"` (scores unreliable) until the backend has
  /// enough data, then `"ready"`.
  Future<StyleTasteProfile> getMyStyleTaste() async {
    debugLog('--- getMyStyleTaste ---');
    final res = await withAuth(
      (token) => http
          .get(Uri.parse(_styleTasteUrl), headers: authHeaders(token))
          .timeout(_styleTasteTimeout),
    );
    final data = _data(decodeMap(res, op: 'getMyStyleTaste'));
    debugLog('--- getMyStyleTaste status: ${data['status']} ---');
    return StyleTasteProfile.fromApi(data);
  }

  /// Outfit counts per style tag, sorted high to low by the backend.
  Future<List<StyleProfileItem>> getMyStyleProfile() async {
    debugLog('--- getMyStyleProfile ---');
    final res = await withAuth(
      (token) => http
          .get(Uri.parse(_styleProfileUrl), headers: authHeaders(token))
          .timeout(_quick),
    );
    final data = _data(decodeMap(res, op: 'getMyStyleProfile'));
    final items = data['items'];
    if (items is! List) return const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(StyleProfileItem.fromJson)
        .toList();
  }

  Future<UserProfile> updateMyProfile({
    String? name,
    String? gender,
    String? birthday,
    num? height,
    num? weight,
    String? unitSystem,
    String? location,
    double? locationLatitude,
    double? locationLongitude,
    num? temperatureOffsetC,
    String? locale,
  }) async {
    // Null means "leave unchanged", so this can't clear a field. A changed
    // [location] sent without coordinates makes the backend drop the old
    // ones and fall back to geocoding the name.
    assert(
      (locationLatitude == null) == (locationLongitude == null),
      'send both locationLatitude and locationLongitude, or neither',
    );
    debugLog('--- updateMyProfile ---');
    final uri = Uri.parse(_baseUrl);

    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name;
    if (gender != null) payload['gender'] = gender;
    if (birthday != null) payload['birthday'] = birthday;
    if (height != null) payload['height'] = height;
    if (weight != null) payload['weight'] = weight;
    if (unitSystem != null) payload['unit_system'] = unitSystem;
    if (location != null) payload['location'] = location;
    if (locationLatitude != null && locationLongitude != null) {
      payload['location_latitude'] = locationLatitude;
      payload['location_longitude'] = locationLongitude;
    }
    if (temperatureOffsetC != null) {
      payload['temperature_offset_c'] = temperatureOffsetC;
    }
    if (locale != null) payload['locale'] = locale;

    final res = await withAuth(
      (token) => http
          .patch(uri, headers: authHeaders(token), body: jsonEncode(payload))
          .timeout(_quick),
    );

    final saved = UserProfile.fromJson(
      _data(decodeMap(res, op: 'updateMyProfile')),
    );
    if (temperatureOffsetC != null) _temperatureOffsetChanges.add(null);
    return saved;
  }

  /// Permanent, including all stored files. 404 counts as success.
  Future<void> deleteMyAccount() async {
    debugLog('--- deleteMyAccount ---');
    await deleteIdempotent(Uri.parse(_baseUrl), op: 'deleteMyAccount');
  }
}
