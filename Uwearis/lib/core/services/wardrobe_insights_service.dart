import 'dart:async';

import 'package:http/http.dart' as http;

import '../../data/garment.dart';
import '../../data/wardrobe_insights.dart';
import '../config/app_config.dart';
import '../utils/crash_handler.dart';
import '../utils/debug_log.dart';
import 'base_service.dart';

/// Wardrobe Insights' read-only counts: free, no AI, writes nothing.
class WardrobeInsightsService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/garments/insights';

  Future<WardrobeInsights> getInsights() async {
    debugLog('--- getInsights ---');
    final res = await withAuth(
      (token) => http
          .get(Uri.parse(_baseUrl), headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final data = decodeMap(res, op: 'getWardrobeInsights')['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getInsights: response missing data object');
    }
    return WardrobeInsights.fromJson(data);
  }

  /// One page of the garments in no saved outfit; [category] null is All.
  Future<UnstyledGarmentPage> getUnstyled({
    GarmentCategory? category,
    int page = 1,
    int size = 20,
  }) async {
    debugLog('--- getUnstyled: ${category?.apiValue ?? 'all'} p$page ---');
    final uri = Uri.parse('$_baseUrl/unstyled').replace(
      queryParameters: {
        'page': '$page',
        'size': '$size',
        'category': ?category?.apiValue,
      },
    );
    final res = await withAuth(
      (token) => http
          .get(uri, headers: authHeaders(token))
          .timeout(const Duration(seconds: 15)),
      retryOnTimeout: true,
    );
    final data = decodeMap(res, op: 'getUnstyledGarments')['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('getUnstyled: response missing data object');
    }
    final result = UnstyledGarmentPage.fromJson(data);
    if (result.skipped > 0) {
      // Counts only: a row's fields may be the user's.
      GlobalErrorHandler.recordNonFatal(
        const FormatException('unstyled garment rows without a usable id'),
        StackTrace.current,
        reason: 'getUnstyled dropped malformed rows',
        keys: {'skipped': '${result.skipped}', 'page': '$page'},
      );
    }
    return result;
  }
}
