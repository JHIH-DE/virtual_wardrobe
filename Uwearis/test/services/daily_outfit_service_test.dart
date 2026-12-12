import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/daily_outfit_service.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/temperature_fit.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/daily_outfits';

http.Response _jsonResponse(Object? body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

Map<String, dynamic> _envelope(Object? data) => {
  'success': true,
  'message': 'ok',
  'data': data,
  'error_code': null,
};

void main() {
  setUp(setUpFakeAuth);

  group('getDailyOutfit', () {
    test('GETs the target date and parses the outfits list', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'outfits': [
              {
                'outfit_id': 1,
                'group_id': 5,
                'group_type': 'general',
                'result_image_url': 'https://example.com/1.jpg',
              },
            ],
          }),
        );
      });

      final outfits = await http.runWithClient(
        () => DailyOutfitService().getDailyOutfit('2026-09-02'),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.toString(), '$_base/2026-09-02');
      expect(outfits, hasLength(1));
      expect(outfits!.single.id, 1);
    });

    test(
      'returns null when data is null (no plan for that date yet)',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse(_envelope(null)),
        );

        final outfits = await http.runWithClient(
          () => DailyOutfitService().getDailyOutfit('2026-09-02'),
          () => client,
        );

        expect(outfits, isNull);
      },
    );

    test(
      'drops options that are outside the day (never recommended)',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse(
            _envelope({
              'temperature_status': 'comfortable',
              'outfits': [
                {'outfit_id': 1, 'temperature_fit': 'comfortable'},
                {'outfit_id': 2, 'temperature_fit': 'outside'},
                {'outfit_id': 3, 'temperature_fit': 'someday_new_value'},
              ],
            }),
          ),
        );

        final plan = await http.runWithClient(
          () => DailyOutfitService().getDailyOutfit('2026-12-11'),
          () => client,
        );

        expect(plan!.map((o) => o.id), [1, 3]);
        // An unknown fit reads as unknown, not as a crash or a label.
        expect(plan[1].temperatureFit, isNull);
      },
    );

    test('an empty plan has no day status', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'temperature_status': 'outside',
            'felt_temperature_c': 30,
            'outfits': [
              {'outfit_id': 2, 'temperature_fit': 'outside'},
            ],
          }),
        ),
      );

      final plan = await http.runWithClient(
        () => DailyOutfitService().getDailyOutfit('2026-12-11'),
        () => client,
      );

      expect(plan, isEmpty);
      expect(plan!.temperatureStatus, isNull);
      expect(plan.feltTemperatureC, 30.0);
    });

    test('throws when data is present but has no outfits list', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({})),
      );

      await expectLater(
        http.runWithClient(
          () => DailyOutfitService().getDailyOutfit('2026-09-02'),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    // testWidgets for its fake clock, so the 15s timeouts elapse instantly.
    testWidgets('times out a stalled request after one retry', (tester) async {
      var calls = 0;
      Object? error;
      http.runWithClient(
        () => DailyOutfitService()
            .getDailyOutfit('2026-09-02')
            .then<void>((_) {}, onError: (Object e) => error = e),
        () => MockClient((request) {
          calls++;
          return Completer<http.Response>().future;
        }),
      );

      await tester.pump(const Duration(seconds: 15));
      expect(calls, 1);
      expect(error, isNull);

      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 15));
      expect(calls, 2);
      expect(error, isA<TimeoutException>());
    });
  });

  group('generate', () {
    test(
      'POSTs the date and alternatives without the removed default_occasion',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({
              'id': 169,
              'date': '2026-10-17',
              'occasion': 'casual_daily',
              'options': [
                {'id': 362, 'option_type': 'primary', 'outfit_id': 148},
                {'id': 363, 'option_type': 'alternative', 'outfit_id': 62},
              ],
              'outfits': [
                {'outfit_id': 148, 'group_id': 78, 'group_type': 'general'},
                {'outfit_id': 62, 'group_id': 30, 'group_type': 'general'},
              ],
            }),
          );
        });

        final outfits = await http.runWithClient(
          () => DailyOutfitService().generate(
            date: DateTime(2026, 10, 17),
            alternativesPerDay: 1,
          ),
          () => client,
        );

        expect(captured.method, 'POST');
        expect(captured.url.toString(), '$_base/generate');
        expect(jsonDecode(captured.body), {
          'date': '2026-10-17',
          'alternatives_per_day': 1,
          'allow_partial': false,
        });
        expect(outfits.map((o) => o.id), [148, 62]);
        // A v1 / pre-v2 reply: no day status or fits, no crash.
        expect(outfits.temperatureStatus, isNull);
        expect(outfits.feltTemperatureC, isNull);
        expect(outfits.first.temperatureFit, isNull);
      },
    );

    test('sends allow_partial and parses a partial v2 plan', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'felt_temperature_c': 7.5,
            'temperature_status': 'near',
            'outfits': [
              {
                'outfit_id': 148,
                'group_id': 78,
                'suitable_temp_min_c': 10,
                'suitable_temp_max_c': 18,
                'suitable_temp_optimal_c': 13.4,
                'temperature_fit': 'near',
                'temperature_hint': 'may_feel_cold',
              },
            ],
          }),
        );
      });

      final plan = await http.runWithClient(
        () => DailyOutfitService().generate(
          date: DateTime(2026, 12, 11),
          alternativesPerDay: 2,
          allowPartial: true,
        ),
        () => client,
      );

      expect(jsonDecode(captured.body)['allow_partial'], isTrue);
      expect(plan, hasLength(1));
      expect(plan.temperatureStatus, TemperatureFit.near);
      expect(plan.isOnlyNear, isTrue);
      expect(plan.feltTemperatureC, 7.5);
      expect(plan.single.suitableTempOptimalC, 13.4);
      expect(plan.single.temperatureFit, TemperatureFit.near);
      expect(plan.single.temperatureHint, TemperatureHint.mayFeelCold);
    });

    test('surfaces INSUFFICIENT_OUTFIT_DATA as an ApiException', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'success': false,
          'message': 'Not enough outfits',
          'data': null,
          'error_code': 'INSUFFICIENT_OUTFIT_DATA',
        }, status: 422),
      );

      await expectLater(
        http.runWithClient(
          () => DailyOutfitService().generate(date: DateTime(2026, 10, 17)),
          () => client,
        ),
        throwsA(
          isA<ApiException>()
              .having(
                (e) => e.errorCode,
                'errorCode',
                'INSUFFICIENT_OUTFIT_DATA',
              )
              .having((e) => e.params, 'params', isNull),
        ),
      );
    });

    test('carries the 422 params for the empty state', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'success': false,
          'message': 'Not enough outfits',
          'data': null,
          'error_code': 'INSUFFICIENT_OUTFIT_DATA',
          'params': {
            'required': 3,
            'available': 0,
            'reason': 'temperature',
            'felt_temperature_c': 8.0,
            'need': 'warmer',
          },
        }, status: 422),
      );

      ApiException? error;
      try {
        await http.runWithClient(
          () => DailyOutfitService().generate(
            date: DateTime(2026, 12, 11),
            allowPartial: true,
          ),
          () => client,
        );
      } on ApiException catch (e) {
        error = e;
      }
      final shortage = DailyOutfitShortage.fromParams(error!.params);
      expect(shortage!.reason, DailyOutfitShortageReason.temperature);
      expect(shortage.need, DailyOutfitNeed.warmer);
      expect(shortage.feltTemperatureC, 8.0);
    });
  });

  group('getTemperatureCoverage', () {
    test('GETs temperature-coverage and parses the bands', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'temperature_offset_c': 0.0,
            'usable_outfit_count': 55,
            'enough_count': 3,
            'bands': [
              {
                'min_c': null,
                'max_c': 12,
                'outfit_count': 5,
                'status': 'enough',
              },
              {'min_c': 15, 'max_c': 18, 'outfit_count': 0, 'status': 'none'},
              {'min_c': 33, 'max_c': null, 'outfit_count': 2, 'status': 'few'},
            ],
          }),
        );
      });

      final coverage = await http.runWithClient(
        () => DailyOutfitService().getTemperatureCoverage(),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.toString(), '$_base/temperature-coverage');
      expect(coverage.usableOutfitCount, 55);
      expect(coverage.enoughCount, 3);
      expect(coverage.bands, hasLength(3));
      expect(coverage.bands.first.minC, isNull);
      expect(coverage.bands.first.maxC, 12);
      expect(coverage.bands[1].outfitCount, 0);
    });

    test('throws when data is missing', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null)),
      );

      await expectLater(
        http.runWithClient(
          () => DailyOutfitService().getTemperatureCoverage(),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
