import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/profile_data.dart';
import '../../data/style_profile.dart';
import '../../data/style_taste.dart';
import '../../data/user_profile.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import '../utils/idempotency_key.dart';
import '../utils/keyed_resend.dart';
import '../utils/try_on_request.dart' show mayStillBeRunning;
import 'api_exception.dart';
import 'auth_storage.dart';
import 'base_service.dart';
import 'points_service.dart';

/// A base model generation got no reply, or was still running when waiting
/// ended: it may yet finish (and use the points or the free one). Its key is
/// kept, so generating again from the same photos replays it.
class BaseModelOutcomeUnknown implements Exception {
  const BaseModelOutcomeUnknown();
}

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
  // Synchronous AI generation: past the backend's 150s deadline.
  static const _generateTimeout = Duration(seconds: 170);

  static const _baseModelPendingPrefix = 'base_model_pending_';

  /// How long a generation keeps resending, from its first send: past the
  /// backend's 240s lease, after which it has finished or answers 504
  /// `BASE_MODEL_GENERATION_EXPIRED`.
  @visibleForTesting
  static Duration baseModelWaitBudget = const Duration(seconds: 270);
  @visibleForTesting
  static DateTime Function() baseModelNow = DateTime.now;
  @visibleForTesting
  static Future<void> Function(Duration) baseModelSleep = Future<void>.delayed;
  @visibleForTesting
  static Random baseModelRandom = Random();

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
      baseModelInputsVersion: data['base_model_inputs_version']?.toString(),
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
  ///
  /// One `Idempotency-Key` per generation, kept per account in
  /// SharedPreferences for [keptKeyMaxAge] (it survives a relaunch and a
  /// sign-out) with its body and [inputs] (`base_model_inputs_version`), or
  /// until [forgetPendingBaseModel]. While one is
  /// pending the next call resends it with its own body, whatever [mode] is
  /// now, so a retry replays rather than charges; only a known [inputs] that
  /// differs from the pending one's (a new photo or measurement) starts a new
  /// generation. Unknown inputs (null) never do. 409
  /// `BASE_MODEL_GENERATION_IN_PROGRESS` is resent under the same key; a
  /// lost reply too, once the backend has shown it honours keys, otherwise
  /// (and when [baseModelWaitBudget] runs out) [BaseModelOutcomeUnknown].
  /// Any answer of the backend's own (an `error_code`, a 4xx) ends the key;
  /// a bare 5xx or an unreadable 2xx is [BaseModelOutcomeUnknown].
  Future<GeneratedBaseModel> generateBaseModel({
    required BaseModelGenerationMode mode,
    required String? inputs,
  }) async {
    debugLog('--- generateBaseModel: mode=${mode.apiValue} ---');
    final ensureSession = sessionGuard();
    final slot =
        '$_baseModelPendingPrefix${await AuthStorage.getUserId() ?? '-'}';
    final (:key, :body) = await _baseModelKey(
      slot,
      body: jsonEncode({'mode': mode.apiValue}),
      inputs: inputs,
    );
    final Map<String, dynamic> data;
    try {
      data = await PointsService.charged(
        feature: ChargedFeature.baseModel,
        () => sendKeyedRequest(
          send: (timeout) async {
            final res = await withAuth(
              (token) => http
                  .post(
                    Uri.parse('$_baseModelUrl/generate'),
                    headers: {...authHeaders(token), 'Idempotency-Key': key},
                    body: body,
                  )
                  .timeout(timeout),
            );
            if (res.statusCode == 402) {
              Analytics.pointsInsufficient(ChargedFeature.baseModel);
            }
            return _data(decodeMap(res, op: 'generateBaseModel'));
          },
          isRunning: (e) =>
              e is ApiException &&
              e.errorCode == 'BASE_MODEL_GENERATION_IN_PROGRESS',
          isLost: mayStillBeRunning,
          unknown: () => const BaseModelOutcomeUnknown(),
          ensureSession: ensureSession,
          waitBudget: baseModelWaitBudget,
          requestTimeout: _generateTimeout,
          now: baseModelNow,
          sleep: baseModelSleep,
          random: baseModelRandom,
          op: 'generateBaseModel',
        ),
      );
    } on ApiException catch (e) {
      if (isKeyedAnswer(statusCode: e.statusCode, errorCode: e.errorCode)) {
        await _forgetBaseModelKey(slot);
        rethrow;
      }
      // A bare or catch-all 5xx may follow the charge and the work:
      // unknown, so the key stays and a retry replays it.
      throw const BaseModelOutcomeUnknown();
    }
    final url = data['object_url']?.toString();
    // Charged but unreadable: unknown, and the kept key replays it.
    if (url == null) throw const BaseModelOutcomeUnknown();
    await _forgetBaseModelKey(slot);
    Analytics.baseModelCreated();
    return GeneratedBaseModel(
      image: UploadedImage(
        url: url,
        cacheKey: data['object_cache_key']?.toString(),
      ),
      freeAvailable: data['free_available'] == true,
    );
  }

  Future<({String key, String body})> _baseModelKey(
    String slot, {
    required String body,
    required String? inputs,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(slot);
      final kept = raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
      if (kept != null && !isKeptKeyExpired(kept['at'], baseModelNow())) {
        final keptInputs = kept['inputs'] as String?;
        if (keptInputs == null || inputs == null || keptInputs == inputs) {
          if (keptInputs == null && inputs != null) {
            await prefs.setString(
              slot,
              jsonEncode({...kept, 'inputs': inputs}),
            );
          }
          return (key: kept['key'] as String, body: kept['body'] as String);
        }
      }
      final fresh = newIdempotencyKey();
      await prefs.setString(
        slot,
        jsonEncode({
          'key': fresh,
          'body': body,
          'inputs': inputs,
          'at': baseModelNow().millisecondsSinceEpoch,
        }),
      );
      return (key: fresh, body: body);
    } catch (e) {
      // Only a relaunch loses it; this run still sends a key.
      debugLog(
        'generateBaseModel: failed to keep pending key: ${e.runtimeType}',
      );
      return (key: newIdempotencyKey(), body: body);
    }
  }

  /// Drops this account's kept key once the page has seen its generation
  /// land some other way (a profile re-read after [BaseModelOutcomeUnknown]),
  /// so the next generation is a new one, not a replay of that model.
  Future<void> forgetPendingBaseModel() async {
    try {
      await _forgetBaseModelKey(
        '$_baseModelPendingPrefix${await AuthStorage.getUserId() ?? '-'}',
      );
    } catch (e) {
      debugLog('forgetPendingBaseModel failed: ${e.runtimeType}');
    }
  }

  Future<void> _forgetBaseModelKey(String slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(slot);
    } catch (e) {
      debugLog('generateBaseModel: failed to drop pending key: $e');
    }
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
