import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../data/daily_outfit_pin.dart';
import '../../data/daily_outfit_plan.dart';
import '../../data/temperature_coverage.dart';
import '../config/app_config.dart';
import '../utils/debug_log.dart';
import 'base_service.dart';

/// `/daily_outfits`: a day's options point at the user's own `general`
/// outfits — during a trip, that trip's outfits first — picked server-side
/// by rules (no AI render, no quota). Only
/// [generate] creates a plan; nothing does it in the background.
class DailyOutfitService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/daily_outfits';

  /// Fetches [targetDate]'s plan (`yyyy-MM-dd`). Returns null if no plan
  /// exists yet for that date; a plan whose options no longer suit the day
  /// comes back empty.
  Future<DailyOutfitPlan?> getDailyOutfit(String targetDate) async {
    debugLog('--- getDailyOutfit: $targetDate ---');
    final uri = Uri.parse('$_baseUrl/$targetDate');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final envelope = decodeMap(res, op: 'getDailyOutfit');
    final data = envelope['data'];
    if (data == null) {
      debugLog('getDailyOutfit: $targetDate -> data is null (no plan yet)');
      return null;
    }
    if (data is! Map<String, dynamic>) {
      throw Exception('getDailyOutfit: invalid response');
    }
    return _parsePlan(data, op: 'getDailyOutfit');
  }

  DailyOutfitPlan _parsePlan(Map<String, dynamic> data, {required String op}) {
    if (data['outfits'] is! List) {
      throw Exception('$op: response missing outfits list');
    }
    final plan = DailyOutfitPlan.fromJson(data);
    debugLog(
      '$op: ${plan.length} options, status=${plan.temperatureStatus?.name}',
    );
    return plan;
  }

  /// Picks (or overwrites) [date]'s plan; randomized, so a repeat call
  /// usually differs. Overwriting leaves the outfits themselves untouched.
  ///
  /// Null [occasion] reuses the stored one (server default `casual_daily`).
  /// [alternativesPerDay] is 0-3. With [allowPartial] the backend returns
  /// however many suit the day (1 to `1 + alternativesPerDay`) and answers
  /// 422 `INSUFFICIENT_OUTFIT_DATA` only for none; without it, for fewer
  /// than all of them. That 422 carries `params` (see
  /// [DailyOutfitShortage.fromParams]) on a backend that knows it.
  Future<DailyOutfitPlan> generate({
    required DateTime date,
    String? occasion,
    int alternativesPerDay = 0,
    bool allowPartial = false,
  }) async {
    debugLog('--- generate: date=${DateFormat('yyyy-MM-dd').format(date)} ---');
    final uri = Uri.parse('$_baseUrl/generate');

    final body = {
      'date': DateFormat('yyyy-MM-dd').format(date),
      'occasion': ?occasion,
      'alternatives_per_day': alternativesPerDay,
      'allow_partial': allowPartial,
    };

    final res = await withAuth(
      (token) => http
          .post(uri, headers: authHeaders(token), body: jsonEncode(body))
          .timeout(const Duration(seconds: 30)),
    );

    final data = decodeMap(res, op: 'generate')['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('generate: response missing data object');
    }
    return _parsePlan(data, op: 'generate');
  }

  /// Pins [outfitId] to [date] (replacing that day's pin). A day that already
  /// has a plan comes back re-ordered with it first. 400s:
  /// [DailyOutfitPinErrorCode]. The backend decides "today" in Taipei time,
  /// like [generate].
  Future<DailyOutfitPinChange> pinOutfit({
    required DateTime date,
    required int outfitId,
  }) async {
    final day = dailyOutfitDateKey(date);
    debugLog('--- pinOutfit: date=$day outfit=$outfitId ---');
    final uri = Uri.parse('$_baseUrl/$day/pin');
    final res = await withAuth(
      (token) => http
          .put(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'outfit_id': outfitId}),
          )
          .timeout(const Duration(seconds: 15)),
      // Same day + outfit again: idempotent.
      retryOnTimeout: true,
    );
    return _parsePinChange(date, decodeMap(res, op: 'pinOutfit')['data']);
  }

  /// Removes [date]'s pin; succeeds when there is none.
  Future<DailyOutfitPinChange> unpinOutfit(DateTime date) async {
    final day = dailyOutfitDateKey(date);
    debugLog('--- unpinOutfit: date=$day ---');
    final uri = Uri.parse('$_baseUrl/$day/pin');
    final res = await withAuth(
      (token) => http
          .delete(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    return _parsePinChange(date, decodeMap(res, op: 'unpinOutfit')['data']);
  }

  DailyOutfitPinChange _parsePinChange(DateTime date, Object? data) {
    if (data is! Map<String, dynamic>) {
      throw Exception('pin change: response missing data object');
    }
    final pin = data['pin'];
    final plan = data['daily_outfit'];
    return DailyOutfitPinChange(
      date: DateTime(date.year, date.month, date.day),
      pin: pin is Map<String, dynamic> ? DailyOutfitPin.fromJson(pin) : null,
      dailyOutfit: plan is Map<String, dynamic>
          ? _parsePlan(plan, op: 'pin change')
          : null,
    );
  }

  /// The pins from [from] to [to] (inclusive, at most 62 days), past days
  /// included, by date.
  Future<List<DailyOutfitPin>> getPins({
    required DateTime from,
    required DateTime to,
  }) async {
    final fromKey = dailyOutfitDateKey(from);
    final toKey = dailyOutfitDateKey(to);
    debugLog('--- getPins: $fromKey..$toKey ---');
    final uri = Uri.parse(
      '$_baseUrl/pins',
    ).replace(queryParameters: {'from': fromKey, 'to': toKey});
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final data = decodeMap(res, op: 'getPins')['data'];
    final pins = data is Map<String, dynamic> ? data['pins'] : null;
    if (pins is! List) throw Exception('getPins: response missing pins list');
    // One malformed pin is dropped rather than failing the whole month.
    final parsed = <DailyOutfitPin>[];
    for (final json in pins.whereType<Map<String, dynamic>>()) {
      try {
        parsed.add(DailyOutfitPin.fromJson(json));
      } on FormatException catch (e) {
        debugLog('getPins: skipping a malformed pin: ${e.message}');
      }
    }
    return parsed..sort((a, b) => a.date.compareTo(b.date));
  }

  /// Per temperature band, how many outfits [generate] could pick from.
  /// Free, no AI.
  Future<TemperatureCoverage> getTemperatureCoverage() async {
    debugLog('--- getTemperatureCoverage ---');
    final uri = Uri.parse('$_baseUrl/temperature-coverage');
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final data = decodeMap(res, op: 'getTemperatureCoverage')['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getTemperatureCoverage: response missing data object');
    }
    return TemperatureCoverage.fromJson(data);
  }
}
