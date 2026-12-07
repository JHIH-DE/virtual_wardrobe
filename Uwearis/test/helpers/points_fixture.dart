import 'dart:convert';

import 'package:http/http.dart' as http;

/// A `GET /points` `data` object.
Map<String, dynamic> pointsSummaryJson({
  int balance = 140,
  int dailyGrant = 15,
  bool claimedToday = true,
  int? nextGrant = 15,
  String? subscriptionExpiresAt,
  Map<String, int> costs = const {'try_on': 30, 'garment_analysis': 1},
  Map<String, int> freePerDay = const {},
  Map<String, int> freeLeftToday = const {},
}) => {
  'balance': balance,
  'cap': 30000,
  'daily_grant': dailyGrant,
  'claimed_today': claimedToday,
  'next_claim_at': '2026-11-10T00:00:00+08:00',
  'next_grant': ?nextGrant,
  'subscription': {
    'active': subscriptionExpiresAt != null,
    'expires_at': subscriptionExpiresAt,
  },
  'costs': costs,
  'free_per_day': freePerDay,
  'free_left_today': freeLeftToday,
};

/// True for `GET /api/v1/points` (not its sub-paths).
bool isPointsSummaryPath(String path) => path.endsWith('/points');

/// A `GET /points` reply for a mock backend whose test isn't about points.
http.Response pointsSummaryResponse() => http.Response(
  jsonEncode({'success': true, 'message': '', 'data': pointsSummaryJson()}),
  200,
  headers: {'content-type': 'application/json'},
);
