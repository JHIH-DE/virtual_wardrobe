import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/garment.dart';
import '../../data/packing_analysis.dart';
import '../../data/trip.dart';
import '../../data/trip_outfit.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import '../utils/idempotency_key.dart';
import '../utils/keyed_resend.dart';
import '../utils/try_on_request.dart';
import 'api_exception.dart';
import 'auth_storage.dart';
import 'base_service.dart';
import 'points_service.dart';

/// A packing analysis or outfit generation got no reply, or was still
/// running when waiting ended: it may yet finish and be charged. Its key is
/// kept, so the next request of the same task replays instead of charging.
class TripAiOutcomeUnknown implements Exception {
  const TripAiOutcomeUnknown();
}

/// A packing analysis that finished earlier (and was paid for) has since
/// been cleared by an itinerary edit. Its key is spent; a new analysis is a
/// new charge and needs the user's confirmation.
class PackingAnalysisCleared implements Exception {
  const PackingAnalysisCleared();
}

class TripService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/trip_plans';

  static const _pendingKeyPrefix = 'trip_ai_pending_';

  /// How long a paid trip AI request keeps resending, from its first send:
  /// past the backend's 120s lease, after which it has finished or answers
  /// 504 `..._EXPIRED`.
  @visibleForTesting
  static Duration aiWaitBudget = const Duration(seconds: 150);

  static const _aiRequestTimeout = Duration(seconds: 90);

  @visibleForTesting
  static DateTime Function() aiNow = DateTime.now;
  @visibleForTesting
  static Future<void> Function(Duration) aiSleep = Future<void>.delayed;
  @visibleForTesting
  static Random aiRandom = Random();

  /// `decodeMap` + `data`, asserting it's a JSON object.
  Map<String, dynamic> _dataObject(http.Response res, {required String op}) {
    final data = decodeMap(res, op: op)['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('$op: response missing data object');
    }
    return data;
  }

  /// [days] is optional (the backend derives one day per date in [legs]) and
  /// only accepts `date`/`activity`; temperature is always filled in
  /// server-side. [activities] is a creation-time default for days without
  /// their own `activity` and is not returned by any GET.
  Future<int> createTrip({
    required String name,
    required List<TripLeg> legs,
    required List<String> activities,
    List<Map<String, dynamic>>? days,
  }) async {
    debugLog('--- createTrip ---');
    final uri = Uri.parse(_baseUrl);

    final body = {
      "name": name,
      "legs": legs.map((l) => l.toJson()).toList(),
      "activity": activities,
      "days": ?days,
    };

    final res = await withAuth(
      (token) => http
          .post(uri, headers: authHeaders(token), body: jsonEncode(body))
          // Server-side per-day weather lookups take longer than 15s.
          .timeout(const Duration(seconds: 45)),
    );

    final envelope = decodeMap(res, op: 'createTrip');
    final data = envelope['data'];

    if (data is! Map<String, dynamic>) {
      throw Exception('createTrip: response missing data object');
    }
    final id = (data['id'] as num?)?.toInt();
    if (id == null) throw Exception('createTrip: missing id in response');
    Analytics.tripCreated();
    return id;
  }

  /// [days] keeps existing dates' plans and outfits; a date dropped from
  /// [legs]' span is deleted with its plan/outfits, a new date comes back
  /// empty. Per day, omitting `activity` keeps it and omitting temperature
  /// makes the backend refetch it. There is no trip-level activity field.
  Future<void> updateTrip(
    int tripId, {
    String? name,
    List<TripLeg>? legs,
    List<Map<String, dynamic>>? days,
  }) async {
    debugLog('--- updateTrip id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId');

    final body = <String, dynamic>{
      'name': ?name,
      if (legs != null) 'legs': legs.map((l) => l.toJson()).toList(),
      'days': ?days,
    };

    final res = await withAuth(
      (token) => http
          .patch(uri, headers: authHeaders(token), body: jsonEncode(body))
          // Re-resolves weather server-side, like createTrip.
          .timeout(const Duration(seconds: 45)),
    );

    decodeMap(res, op: 'updateTrip');
  }

  Future<List<Trip>> getTrips() async {
    debugLog('--- getTrips ---');
    final uri = Uri.parse(_baseUrl);

    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );

    final envelope = decodeMap(res, op: 'getTrips');
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getTrips: response missing data object');
    }
    final items = data['items'];
    if (items is! List) {
      throw Exception('getTrips: response missing items array');
    }
    return items
        .whereType<Map<String, dynamic>>()
        .map((j) => Trip.fromJson(j))
        .toList();
  }

  /// Packs [garmentIds] in one transaction (already-packed ones are
  /// skipped) and returns the resulting suitcase.
  Future<List<Garment>> addSuitcaseItems(
    int tripId, {
    required List<int> garmentIds,
  }) async {
    debugLog('--- addSuitcaseItems: tripId=$tripId garmentIds=$garmentIds ---');
    final uri = Uri.parse('$_baseUrl/$tripId/suitcase-items');

    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'garment_ids': garmentIds}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    final items =
        (_dataObject(res, op: 'addSuitcaseItems')['suitcase_items'] as List?) ??
        const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(Garment.fromTripItemJson)
        .toList();
  }

  /// Trip outfits using [garmentId] are kept and marked missing.
  Future<void> removeSuitcaseItem(int tripId, {required int garmentId}) async {
    debugLog('--- removeSuitcaseItem tripId=$tripId garmentId=$garmentId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/suitcase-items/$garmentId');

    final res = await withAuth(
      (token) => http
          .delete(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
    );

    decodeMap(res, op: 'removeSuitcaseItem');
  }

  Future<void> deleteTrip(int tripId) async {
    debugLog('--- deleteTrip id=$tripId ---');
    // A retry after a lost reply finds the trip gone: 404 TRIP_NOT_FOUND.
    await deleteIdempotent(
      Uri.parse('$_baseUrl/$tripId'),
      op: 'deleteTrip',
      goneErrorCode: 'TRIP_NOT_FOUND',
    );
  }

  /// Runs the AI packing analysis (charged, so only after the user agreed)
  /// and stores it; [getTripSuggestion] reads the stored one.
  ///
  /// One `Idempotency-Key` per trip's analysis, kept per account until the
  /// backend answers it (see [_sendTripAi]). A kept key whose analysis was
  /// since cleared or replaced answers `TRIP_PACKING_ANALYSIS_SUPERSEDED`:
  /// the stored analysis is returned if there is one, otherwise it throws
  /// [PackingAnalysisCleared]. Never a new charged run: the user agreed to
  /// the old one, so a new one needs their go-ahead again.
  Future<PackingAnalysis> analyzeTrip(int tripId) async {
    debugLog('--- analyzeTrip id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/packing-analysis');
    try {
      return PackingAnalysis.fromJson(
        (await _sendTripAi(
          uri,
          slot: await _pendingKeySlot(tripId, 'packing'),
          feature: ChargedFeature.tripAnalyze,
          runningCode: 'TRIP_PACKING_IN_PROGRESS',
          op: 'analyzeTrip',
        )).data,
      );
    } on ApiException catch (e) {
      if (e.errorCode != 'TRIP_PACKING_ANALYSIS_SUPERSEDED') rethrow;
    }
    final stored = await getTripSuggestion(tripId);
    if (stored != null) return stored;
    throw const PackingAnalysisCleared();
  }

  /// The stored packing analysis; null when there is none (never run, or
  /// cleared by an itinerary edit).
  Future<PackingAnalysis?> getTripSuggestion(int tripId) async {
    debugLog('--- getTripSuggestion id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/packing-analysis');

    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    try {
      return PackingAnalysis.fromJson(
        _dataObject(res, op: 'getTripSuggestion'),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404 && e.errorCode == packingAnalysisNotFoundCode) {
        return null;
      }
      rethrow;
    }
  }

  static const packingAnalysisNotFoundCode = 'PACKING_ANALYSIS_NOT_FOUND';

  // ---- Trip Outfit Collection: every call returns the whole collection ----

  Future<TripOutfitCollection> getTripOutfits(int tripId) async {
    debugLog('--- getTripOutfits: id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/outfits');

    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'getTripOutfits'),
    );
  }

  /// Adds every saved outfit that now fits the trip (all garments packed,
  /// suits the weather, not removed before), then returns the collection.
  /// `GET` never does this. No AI; safe to repeat.
  Future<TripOutfitCollection> syncTripOutfits(int tripId) async {
    debugLog('--- syncTripOutfits: id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/sync');

    final res = await withAuth(
      (token) => http
          .post(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'syncTripOutfits'),
    );
  }

  /// Packs [outfitId]'s missing garments and adds the outfit, in one
  /// transaction. `409 TRIP_OUTFIT_ALREADY_ADDED` for the same version,
  /// `409 TRIP_OUTFIT_DUPLICATE` for the same garments.
  Future<TripOutfitCollection> addTripOutfitFromSaved(
    int tripId, {
    required int outfitId,
  }) async {
    debugLog(
      '--- addTripOutfitFromSaved: tripId=$tripId outfitId=$outfitId ---',
    );
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/from-saved');

    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'outfit_id': outfitId}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'addTripOutfitFromSaved'),
    );
  }

  /// [garmentIds] must all be packed and form a complete outfit.
  Future<TripOutfitCollection> createTripOutfit(
    int tripId, {
    required List<int> garmentIds,
  }) async {
    debugLog('--- createTripOutfit: tripId=$tripId garmentIds=$garmentIds ---');
    final uri = Uri.parse('$_baseUrl/$tripId/outfits');

    final res = await withAuth(
      (token) => http
          .post(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'garment_ids': garmentIds}),
          )
          .timeout(const Duration(seconds: 15)),
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'createTripOutfit'),
    );
  }

  /// Changing [garmentIds] drops this trip outfit's own render (the saved
  /// outfit it came from is never touched).
  Future<TripOutfitCollection> updateTripOutfit(
    int tripId, {
    required int tripOutfitId,
    List<int>? garmentIds,
    bool? isPinned,
  }) async {
    debugLog(
      '--- updateTripOutfit: tripId=$tripId tripOutfitId=$tripOutfitId ---',
    );
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/$tripOutfitId');

    final res = await withAuth(
      (token) => http
          .patch(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({
              'garment_ids': ?garmentIds,
              'is_pinned': ?isPinned,
            }),
          )
          .timeout(const Duration(seconds: 15)),
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'updateTripOutfit'),
    );
  }

  /// Leaves the suitcase and the source saved outfit as they are.
  Future<TripOutfitCollection> removeTripOutfit(
    int tripId, {
    required int tripOutfitId,
  }) async {
    debugLog(
      '--- removeTripOutfit: tripId=$tripId tripOutfitId=$tripOutfitId ---',
    );
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/$tripOutfitId');

    final res = await withAuth(
      (token) => http
          .delete(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'removeTripOutfit'),
    );
  }

  /// Removes every trip outfit (protected ones too) and the whole suitcase;
  /// the trip, its legs, the closet and saved outfits stay. `409
  /// TRIP_OUTFIT_GENERATION_IN_PROGRESS` while AI is generating.
  Future<TripOutfitCollection> clearTrip(int tripId) async {
    debugLog('--- clearTrip: id=$tripId ---');
    final uri = Uri.parse('$_baseUrl/$tripId/clear');

    final res = await withAuth(
      (token) => http
          .post(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 30)),
    );

    return TripOutfitCollection.fromJson(_dataObject(res, op: 'clearTrip'));
  }

  /// AI suggestions from the suitcase (no try-on). `409
  /// TRIP_OUTFIT_GENERATION_IN_PROGRESS` while another run is going is
  /// thrown at once, not waited on, and keeps the key.
  ///
  /// One `Idempotency-Key` per trip and mode, kept per account until the
  /// backend answers it (see [_sendTripAi]); a replay returns the trip's
  /// current collection with the original run's counts. A kept key whose
  /// run had too few points (nothing charged) is resent once under a new
  /// key, since the user may have points by now. That answer may also be
  /// the key's first run (its earlier send never arrived), so its saved
  /// outfits are counted in, and if the backend refuses the resend it is
  /// what's returned.
  Future<TripOutfitGenerateResult> generateTripOutfits(
    int tripId, {
    required TripOutfitGenerateMode mode,
  }) async {
    debugLog(
      '--- generateTripOutfits: tripId=$tripId mode=${mode.apiValue} ---',
    );
    final ensureSession = sessionGuard();
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/generate');
    final slot = await _pendingKeySlot(tripId, 'outfits_${mode.apiValue}');
    Future<({Map<String, dynamic> data, bool reusedKey})> send() => _sendTripAi(
      uri,
      body: jsonEncode({'mode': mode.apiValue}),
      slot: slot,
      feature: ChargedFeature.tripOutfits,
      runningCode: 'TRIP_OUTFIT_GENERATION_IN_PROGRESS',
      // The same 409 comes from the trip's soft lock, which a backend
      // without keys also has: it proves nothing about the key.
      runningProvesKey: false,
      ensureSession: ensureSession,
      op: 'generateTripOutfits',
    );
    final first = await send();
    final result = TripOutfitGenerateResult.fromJson(first.data);
    if (!first.reusedKey ||
        result.aiStatus != TripOutfitAiStatus.insufficientPoints) {
      return result;
    }
    ensureSession();
    final TripOutfitGenerateResult resent;
    try {
      // The kept key is gone after that answer, so this send gets a new one.
      resent = TripOutfitGenerateResult.fromJson((await send()).data);
    } on ApiException catch (e) {
      // Still running (this key's run or another's): said as such, not as
      // the first answer's shortfall. An unknown outcome propagates too.
      if (e.errorCode == 'TRIP_OUTFIT_GENERATION_IN_PROGRESS') rethrow;
      debugLog('generateTripOutfits: resend refused: $e');
      return result;
    }
    return TripOutfitGenerateResult(
      collection: resent.collection,
      savedAddedCount: result.savedAddedCount + resent.savedAddedCount,
      aiAddedCount: resent.aiAddedCount,
      replacedCount: result.replacedCount + resent.replacedCount,
      aiStatus: resent.aiStatus,
    );
  }

  Future<String> _pendingKeySlot(int tripId, String task) async =>
      '$_pendingKeyPrefix${await AuthStorage.getUserId() ?? '-'}_${tripId}_$task';

  /// Sends a charged trip AI request under [slot]'s key: 409 [runningCode]
  /// is resent with the same key within [aiWaitBudget] when it
  /// [runningProvesKey], otherwise thrown at once with the key kept; a lost
  /// reply is resent only once the backend has shown it honours keys,
  /// otherwise it throws [TripAiOutcomeUnknown] and keeps the key (across
  /// relaunches and sign-outs, for [keptKeyMaxAge], or until the page sees
  /// the run land and calls [forgetLandedPackingAnalysis] /
  /// [forgetLandedTripOutfits]). Any answer of the backend's own (a readable
  /// 2xx, an `error_code`, a 4xx) ends the key; a bare 5xx or an unreadable
  /// 2xx is unknown too. [reusedKey] says the key was a kept one.
  Future<({Map<String, dynamic> data, bool reusedKey})> _sendTripAi(
    Uri uri, {
    String? body,
    required String slot,
    required ChargedFeature feature,
    required String runningCode,
    bool runningProvesKey = true,
    void Function()? ensureSession,
    required String op,
  }) async {
    final guard = ensureSession ?? sessionGuard();
    final (:key, :reused) = await _pendingKey(slot);
    final Map<String, dynamic> data;
    try {
      data = await PointsService.charged(
        feature: feature,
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
            if (res.statusCode == 402) Analytics.pointsInsufficient(feature);
            final data = decodeMap(res, op: op)['data'];
            // Charged but unreadable: unknown, and the kept key replays it.
            if (data is! Map<String, dynamic>) {
              throw const TripAiOutcomeUnknown();
            }
            return data;
          },
          isRunning: (e) =>
              runningProvesKey &&
              e is ApiException &&
              e.errorCode == runningCode,
          honoursKey: runningProvesKey ? null : (_) => false,
          isLost: mayStillBeRunning,
          unknown: () => const TripAiOutcomeUnknown(),
          ensureSession: guard,
          waitBudget: aiWaitBudget,
          requestTimeout: _aiRequestTimeout,
          now: aiNow,
          sleep: aiSleep,
          random: aiRandom,
          op: op,
        ),
      );
    } on ApiException catch (e) {
      // Without [runningProvesKey] this 409 may be another run's lock (not
      // worth waiting on) or this key's own run still going (a retry after
      // an unknown outcome): the key stays, so a later retry still replays.
      if (!runningProvesKey && e.errorCode == runningCode) rethrow;
      if (isKeyedAnswer(statusCode: e.statusCode, errorCode: e.errorCode)) {
        await _forgetPendingKey(slot);
        rethrow;
      }
      // A bare or catch-all 5xx may follow the charge and the work:
      // unknown, so the key stays and a retry replays it.
      throw const TripAiOutcomeUnknown();
    }
    await _forgetPendingKey(slot);
    return (data: data, reusedKey: reused);
  }

  /// After [TripAiOutcomeUnknown], once a re-read shows the stored
  /// analysis: that run landed, so the next one is new.
  Future<void> forgetLandedPackingAnalysis(int tripId) async =>
      _forgetPendingKey(await _pendingKeySlot(tripId, 'packing'));

  /// After [TripAiOutcomeUnknown], once a re-read shows outfits the trip
  /// didn't have before the request: that run landed, so the next tap of
  /// [mode] is a new run, not a replay of its counts.
  Future<void> forgetLandedTripOutfits(
    int tripId,
    TripOutfitGenerateMode mode,
  ) async => _forgetPendingKey(
    await _pendingKeySlot(tripId, 'outfits_${mode.apiValue}'),
  );

  Future<({String key, bool reused})> _pendingKey(String slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final kept = _readKept(prefs.getString(slot));
      if (kept != null && !isKeptKeyExpired(kept['at'], aiNow())) {
        return (key: kept['key'] as String, reused: true);
      }
      final fresh = newIdempotencyKey();
      await prefs.setString(
        slot,
        jsonEncode({'key': fresh, 'at': aiNow().millisecondsSinceEpoch}),
      );
      return (key: fresh, reused: false);
    } catch (e) {
      // Only a relaunch loses it; this run still sends a key.
      debugLog('trip AI: failed to keep pending key: $e');
      return (key: newIdempotencyKey(), reused: false);
    }
  }

  /// A key kept before the age limit was a bare string: treated as none.
  static Map<String, dynamic>? _readKept(String? raw) {
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic> && json['key'] is String
          ? json
          : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> _forgetPendingKey(String slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(slot);
    } catch (e) {
      debugLog('trip AI: failed to drop pending key: $e');
    }
  }

  /// First render or in-place re-render of [tripOutfitId]'s try-on.
  Future<TripOutfitCollection> tryOnTripOutfit(
    int tripId, {
    required int tripOutfitId,
  }) async {
    debugLog(
      '--- tryOnTripOutfit: tripId=$tripId tripOutfitId=$tripOutfitId ---',
    );
    final uri = Uri.parse('$_baseUrl/$tripId/outfits/$tripOutfitId/try-on');

    final res = await PointsService.charged(
      feature: ChargedFeature.tryOn,
      () => withAuth(
        (token) => http
            .post(uri, headers: authHeaders(token))
            // AI call — generous ceiling.
            .timeout(const Duration(seconds: 90)),
      ),
    );

    return TripOutfitCollection.fromJson(
      _dataObject(res, op: 'tryOnTripOutfit'),
    );
  }
}
