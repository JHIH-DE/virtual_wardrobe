import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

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
