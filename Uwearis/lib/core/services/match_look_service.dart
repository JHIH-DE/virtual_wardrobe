import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/match_a_look.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import '../utils/idempotency_key.dart';
import '../utils/keyed_resend.dart';
import '../utils/try_on_request.dart' show mayStillBeRunning;
import 'auth_storage.dart';
import 'base_service.dart';
import 'points_service.dart';

/// Non-2xx, non-401 Match a Look response, carrying the backend's
/// `error_code` (no person detected, multiple people, closet too small, ...).
class MatchLookException implements Exception {
  final String? errorCode;
  final String message;
  final int? statusCode;

  /// The backend's `params` (a 402's `required`).
  final Map<String, dynamic>? params;
  const MatchLookException(
    this.errorCode,
    this.message, {
    this.statusCode,
    this.params,
  });

  @override
  String toString() => 'MatchLookException($errorCode, $message)';
}

/// A charged Match a Look step whose reply never came, was a bare 5xx or an
/// unreadable 2xx, or that was still running when the wait ended: it may
/// finish and be charged. Retrying the
/// same [MatchLookOperation] replays it instead of charging again.
class MatchLookOutcomeUnknown implements Exception {
  const MatchLookOutcomeUnknown();
}

/// One Match a Look of one photo: the uploaded object and one
/// `Idempotency-Key` per charged step (the reference 1P and the match 3P are
/// separate tasks). Kept while an outcome is unknown, so a retry replays
/// rather than charges; dropped on success or a definite answer (only the
/// match key, when the match step got it — [settleAnswer]).
///
/// [forPhoto] also keeps it per account in SharedPreferences, by the photo's
/// sha256 (never the photo, a token or a URL), so after a relaunch the same
/// photo resumes it: a finished reference isn't sent again and both steps
/// keep their keys.
class MatchLookOperation {
  MatchLookOperation(this.imagePath)
    : photoDigest = null,
      referenceKey = newIdempotencyKey(),
      _matchKey = newIdempotencyKey(),
      _madeAt = MatchLookService.now().millisecondsSinceEpoch;

  MatchLookOperation._(
    this.imagePath, {
    required this.photoDigest,
    required this.referenceKey,
    required String matchKey,
    required int madeAt,
    String? objectName,
    bool referenceDone = false,
  }) : _matchKey = matchKey,
       _madeAt = madeAt,
       _objectName = objectName,
       _referenceDone = referenceDone;

  final String imagePath;
  final String? photoDigest;
  final String referenceKey;
  String _matchKey;
  final int _madeAt;
  String? _objectName;
  bool _referenceDone = false;

  String get matchKey => _matchKey;

  /// Past [keptKeyMaxAge] from when it was made: its keys and its finished
  /// reference no longer stand (the backend keeps one reference per user,
  /// which another device may have replaced since), so the next attempt is
  /// a new operation.
  bool get isExpired => isKeptKeyExpired(_madeAt, MatchLookService.now());

  /// After a definite answer ([MatchLookService.isAnswer]); true when the
  /// whole operation is over. An answer to the match step (402 after a price
  /// change, closet too small, ...) keeps the paid reference, which the
  /// backend still holds, and gives the next match its own key, so a retry
  /// of the same photo doesn't analyse (and charge) the reference again.
  Future<bool> settleAnswer(MatchLookException e) async {
    if (_referenceDone && !MatchLookService.isReferenceGone(e)) {
      _matchKey = newIdempotencyKey();
      await _keep();
      return false;
    }
    await forget();
    return true;
  }

  static const _slotPrefix = 'match_look_pending_';

  static Future<String> _slot() async =>
      '$_slotPrefix${await AuthStorage.getUserId() ?? '-'}';

  /// The kept operation of this account for the same photo, or a new one
  /// (which replaces any kept for another photo: the backend keeps one
  /// reference per user). Unreadable photo or storage → memory only. One
  /// kept past [keptKeyMaxAge] ([isExpired]) is replaced by a new one.
  static Future<MatchLookOperation> forPhoto(String imagePath) async {
    String? digest;
    try {
      digest = sha256.convert(await File(imagePath).readAsBytes()).toString();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(await _slot());
      if (raw != null) {
        final kept = jsonDecode(raw) as Map<String, dynamic>;
        final madeAt = kept['made_at'];
        if (kept['photo'] == digest &&
            !isKeptKeyExpired(madeAt, MatchLookService.now())) {
          return MatchLookOperation._(
            imagePath,
            photoDigest: digest,
            referenceKey: kept['reference_key'] as String,
            matchKey: kept['match_key'] as String,
            madeAt: madeAt as int,
            objectName: kept['object_name'] as String?,
            referenceDone: kept['reference_done'] == true,
          );
        }
      }
    } catch (e) {
      debugLog('MatchLookOperation: no kept operation: ${e.runtimeType}');
    }
    final fresh = MatchLookOperation._(
      imagePath,
      photoDigest: digest,
      referenceKey: newIdempotencyKey(),
      matchKey: newIdempotencyKey(),
      madeAt: MatchLookService.now().millisecondsSinceEpoch,
    );
    await fresh._keep();
    return fresh;
  }

  Future<void> _keep() async {
    if (photoDigest == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        await _slot(),
        jsonEncode({
          'photo': photoDigest,
          'reference_key': referenceKey,
          'match_key': matchKey,
          'made_at': _madeAt,
          'object_name': _objectName,
          'reference_done': _referenceDone,
        }),
      );
    } catch (e) {
      debugLog('MatchLookOperation: failed to keep: ${e.runtimeType}');
    }
  }

  /// Drops the kept copy, unless another operation has replaced it.
  /// Drops this account's kept operation, whichever photo it is for.
  static Future<void> forgetKept() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(await _slot());
    } catch (e) {
      debugLog('MatchLookOperation: failed to forget: ${e.runtimeType}');
    }
  }

  Future<void> forget() async {
    if (photoDigest == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final slot = await _slot();
      final raw = prefs.getString(slot);
      if (raw == null) return;
      final kept = jsonDecode(raw) as Map<String, dynamic>;
      if (kept['reference_key'] == referenceKey) await prefs.remove(slot);
    } catch (e) {
      debugLog('MatchLookOperation: failed to forget: ${e.runtimeType}');
    }
  }
}

class MatchLookService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/match_look';

  /// How long a charged step keeps resending, from its first request: past
  /// the backend's 90s lease, after which it has finished or answers 504.
  @visibleForTesting
  static Duration waitBudget = const Duration(seconds: 100);
  static const _requestTimeout = Duration(seconds: 45);
  @visibleForTesting
  static DateTime Function() now = DateTime.now;
  @visibleForTesting
  static Future<void> Function(Duration) sleep = Future<void>.delayed;
  @visibleForTesting
  static Random random = Random();

  Map<String, dynamic> _decode(http.Response res, {required String op}) {
    throwIfAuthExpired(res);
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw MatchLookException(
        null,
        '$op: invalid response',
        statusCode: res.statusCode,
      );
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final params = body['params'];
      throw MatchLookException(
        body['error_code'] as String?,
        (body['message'] as String?) ?? '$op failed (${res.statusCode})',
        statusCode: res.statusCode,
        params: params is Map<String, dynamic> ? params : null,
      );
    }
    return body;
  }

  Future<InitUploadResult> _initUpload() async {
    debugLog('--- _initUpload ---');
    final uri = Uri.parse('$_baseUrl/reference/init-upload');
    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'content_type': 'image/jpeg'}),
          )
          .timeout(const Duration(seconds: 15)),
    );
    final data = _decode(res, op: 'matchLookInitUpload')['data'];
    if (data is! Map<String, dynamic>) {
      throw const MatchLookException(null, 'matchLookInitUpload: no data');
    }
    return InitUploadResult.fromJson(data);
  }

  /// Uploads and AI-analyzes [op]'s photo, replacing the user's previous
  /// reference (the backend keeps one per user). A retry of the same [op]
  /// skips what already finished and resends the charged step under its key.
  Future<void> uploadReference(MatchLookOperation op) async {
    debugLog('--- uploadReference ---');
    if (op._referenceDone) return;
    // The charged /reference must never go out under the next account.
    final ensureSession = sessionGuard();
    var objectName = op._objectName;
    if (objectName == null) {
      final init = await _initUpload();
      ensureSession();
      await putJpegToSignedUrl(init.uploadUrl, op.imagePath);
      ensureSession();
      op._objectName = objectName = init.objectName;
      await op._keep();
    }
    final uri = Uri.parse('$_baseUrl/reference');
    await _sendCharged(
      uri,
      jsonEncode({'object_name': objectName}),
      op.referenceKey,
      ensureSession,
      running: 'MATCH_LOOK_REFERENCE_IN_PROGRESS',
      op: 'matchLookReference',
    );
    op._referenceDone = true;
    await op._keep();
  }

  /// Matches the closet against the stored reference, under [op]'s match key.
  Future<MatchALookResult> matchLook(MatchLookOperation op) async {
    debugLog('--- matchLook ---');
    final uri = Uri.parse('$_baseUrl/match');
    final data = (await _sendCharged(
      uri,
      null,
      op.matchKey,
      sessionGuard(),
      running: 'MATCH_LOOK_MATCH_IN_PROGRESS',
      op: 'matchLookMatch',
    ))['data'];
    // Charged but unreadable: the kept key replays it.
    if (data is! Map<String, dynamic>) throw const MatchLookOutcomeUnknown();
    return MatchALookResult.fromJson(data);
  }

  /// One charged step: a 409 [running] or (once keys are known to be
  /// honoured) a lost reply is resent with the same key and body. Anything
  /// but the backend's own answer ([isAnswer]) — a bare 5xx, an unreadable
  /// 2xx — may follow the charge, so it is [MatchLookOutcomeUnknown].
  Future<Map<String, dynamic>> _sendCharged(
    Uri uri,
    String? body,
    String key,
    void Function() ensureSession, {
    required String running,
    required String op,
  }) async {
    try {
      return await _sendChargedOnce(
        uri,
        body,
        key,
        ensureSession,
        running: running,
        op: op,
      );
    } on MatchLookException catch (e) {
      if (isAnswer(e)) rethrow;
      throw const MatchLookOutcomeUnknown();
    }
  }

  Future<Map<String, dynamic>> _sendChargedOnce(
    Uri uri,
    String? body,
    String key,
    void Function() ensureSession, {
    required String running,
    required String op,
  }) => PointsService.charged(
    feature: ChargedFeature.matchLook,
    () => sendKeyedRequest(
      send: (timeout) async {
        final res = await withAuth(
          (token) => http
              .post(
                uri,
                headers: {...authHeaders(token), 'Idempotency-Key': key},
                body: body,
              )
              .timeout(timeout),
        );
        if (res.statusCode == 402) {
          Analytics.pointsInsufficient(ChargedFeature.matchLook);
        }
        return _decode(res, op: op);
      },
      isRunning: (e) => e is MatchLookException && e.errorCode == running,
      isLost: _replyLost,
      unknown: () => const MatchLookOutcomeUnknown(),
      ensureSession: ensureSession,
      waitBudget: waitBudget,
      requestTimeout: _requestTimeout,
      now: now,
      sleep: sleep,
      random: random,
      op: op,
    ),
  );

  /// The backend's own answer for a key (it replays the same one), so the
  /// next attempt needs a new [MatchLookOperation].
  static bool isAnswer(MatchLookException e) =>
      isKeyedAnswer(statusCode: e.statusCode, errorCode: e.errorCode);

  /// The stored reference expired or was removed: a new match needs a new
  /// reference too.
  static bool isReferenceGone(MatchLookException e) =>
      e.errorCode == 'MATCH_LOOK_REFERENCE_NOT_FOUND' ||
      e.errorCode == 'FILE_NOT_FOUND';

  static bool _replyLost(Object e) =>
      mayStillBeRunning(e) ||
      (e is MatchLookException &&
          e.errorCode == null &&
          const {502, 503, 504}.contains(e.statusCode));

  /// 404 (nothing to remove) counts as success.
  /// Also drops the kept operation: its finished reference is the one
  /// removed, so a retry of that photo must upload it again.
  Future<void> removeReference() async {
    debugLog('--- removeReference ---');
    await MatchLookOperation.forgetKept();
    await deleteIdempotent(
      Uri.parse('$_baseUrl/reference'),
      op: 'matchLookRemoveReference',
      errorDecode: _decode,
    );
  }
}
