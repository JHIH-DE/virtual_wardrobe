import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/garment_recommendation_service.dart';
import 'package:uwearis/core/services/points_service.dart';
import 'package:uwearis/data/style_type.dart';
import 'package:uwearis/data/temperature_fit.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/outfit/advice';

http.Response _jsonResponse(Object? body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

/// Always answers [value]: no jitter at 0, the most at just under 1.
class _FixedRandom implements Random {
  _FixedRandom(this.value);
  double value;
  @override
  double nextDouble() => value;
  @override
  bool nextBool() => throw UnimplementedError();
  @override
  int nextInt(int max) => throw UnimplementedError();
}

Map<String, dynamic> _envelope(Object? data) => {
  'success': true,
  'message': 'ok',
  'data': data,
  'error_code': null,
};

void main() {
  setUp(setUpFakeAuth);

  group('completeOutfit', () {
    test('POSTs style/temperature/garment_ids/exclude_garment_ids and '
        'parses the result', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'outfit_name': 'Sharp Weekday Look',
            'selected_garment_ids': [101, 205, 88],
            'items': [
              {'garment_id': 101, 'role': 'top', 'order': 0, 'reason': 'r'},
            ],
            'styling_tips': null,
            'reasoning': null,
          }),
        );
      });

      final advice = await http.runWithClient(
        () => GarmentRecommendationService().completeOutfit(
          idempotencyKey: 'k1',
          garmentIds: const [101],
          excludeGarmentIds: const [9, 10],
          style: StyleType.smartCasual,
          temperatureC: 22.5,
        ),
        () => client,
      );

      expect(captured.method, 'POST');
      expect(captured.url.toString(), _base);
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['style'], 'smart_casual');
      expect(body.containsKey('occasion'), isFalse);
      expect(body['temperature_c'], 22.5);
      expect(body['garment_ids'], [101]);
      expect(body['exclude_garment_ids'], [9, 10]);
      expect(advice.garmentIds, [101, 205, 88]);
      // An older backend sends no fit.
      expect(advice.temperatureFit, isNull);
      expect(advice.temperatureHint, isNull);
    });

    test('parses the temperature fit; an unknown one reads as null', () async {
      Future<OutfitAdvice> adviceFor(Map<String, dynamic> extra) =>
          http.runWithClient(
            () => GarmentRecommendationService().completeOutfit(
              idempotencyKey: 'k1',
              garmentIds: const [],
            ),
            () => MockClient(
              (request) async => _jsonResponse(
                _envelope({
                  'selected_garment_ids': [1, 2],
                  'items': <dynamic>[],
                  'suitable_temp_min_c': 18,
                  'suitable_temp_max_c': null,
                  'suitable_temp_optimal_c': null,
                  ...extra,
                }),
              ),
            ),
          );

      final outside = await adviceFor({
        'temperature_fit': 'outside',
        'temperature_hint': 'may_feel_cold',
      });
      expect(outside.temperatureFit, TemperatureFit.outside);
      expect(outside.temperatureHint, TemperatureHint.mayFeelCold);

      final unknown = await adviceFor({
        'temperature_fit': 'way_off',
        'temperature_hint': 42,
      });
      expect(unknown.garmentIds, [1, 2]);
      expect(unknown.temperatureFit, isNull);
      expect(unknown.temperatureHint, isNull);
    });

    test('defaults exclude_garment_ids to an empty list', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({'selected_garment_ids': <int>[], 'items': <dynamic>[]}),
        );
      });

      await http.runWithClient(
        () => GarmentRecommendationService().completeOutfit(
          idempotencyKey: 'k1',
          garmentIds: const [],
        ),
        () => client,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['exclude_garment_ids'], <int>[]);
    });

    test('leaves style out when none is picked (backend infers it)', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({'selected_garment_ids': <int>[], 'items': <dynamic>[]}),
        );
      });

      await http.runWithClient(
        () => GarmentRecommendationService().completeOutfit(
          idempotencyKey: 'k1',
          garmentIds: const [],
        ),
        () => client,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body.containsKey('style'), isFalse);
    });

    test('sends a null temperature_c when the weather is unknown', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({'selected_garment_ids': <int>[], 'items': <dynamic>[]}),
        );
      });

      await http.runWithClient(
        () => GarmentRecommendationService().completeOutfit(
          idempotencyKey: 'k1',
          garmentIds: const [],
        ),
        () => client,
      );

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body.containsKey('temperature_c'), isTrue);
      expect(body['temperature_c'], isNull);
    });

    test('throws when the response is missing selected_garment_ids', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({'items': <dynamic>[]})),
      );

      await expectLater(
        http.runWithClient(
          () => GarmentRecommendationService().completeOutfit(
            idempotencyKey: 'k1',
            garmentIds: const [1],
          ),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('a stalled request is an unknown outcome, not a failure', () async {
      await expectLater(
        http.runWithClient(
          () => GarmentRecommendationService().completeOutfit(
            idempotencyKey: 'k1',
            garmentIds: const [1],
          ),
          () => MockClient((request) async {
            throw TimeoutException('simulated slow request');
          }),
        ),
        throwsA(isA<OutfitAdviceOutcomeUnknown>()),
      );
    });
  });

  group('Idempotency-Key', () {
    final requests = <http.Request>[];
    var balanceReads = 0;
    late StreamSubscription<void> balance;
    // A fake clock: pauses and requests move it, nothing really waits.
    final start = DateTime.utc(2026, 12, 12, 9);
    var clock = start;
    final pauses = <Duration>[];
    final sentAt = <Duration>[];
    var requestTakes = Duration.zero;
    final random = _FixedRandom(0);

    setUp(() {
      requests.clear();
      balanceReads = 0;
      balance = PointsService.balanceChanges.listen((_) => balanceReads++);
      clock = start;
      pauses.clear();
      sentAt.clear();
      requestTakes = Duration.zero;
      random.value = 0;
      GarmentRecommendationService.now = () => clock;
      GarmentRecommendationService.random = random;
      GarmentRecommendationService.sleep = (d) async {
        pauses.add(d);
        clock = clock.add(d);
        // A real (tiny) turn, so a test can act between two requests.
        await Future<void>.delayed(const Duration(milliseconds: 1));
      };
    });
    tearDown(() async {
      await balance.cancel();
      GarmentRecommendationService.now = DateTime.now;
      GarmentRecommendationService.sleep = Future<void>.delayed;
      GarmentRecommendationService.random = Random();
    });

    http.Response ok() => _jsonResponse(
      _envelope({
        'selected_garment_ids': [1, 2],
        'items': <dynamic>[],
      }),
    );
    http.Response error(int status, String? code) => _jsonResponse({
      'success': false,
      'message': 'x',
      'data': null,
      'error_code': code,
    }, status: status);

    /// Answers each request with the next of [answers] (an http.Response,
    /// or an Object to throw).
    Future<OutfitAdvice> send(
      List<Object> answers, {
      bool Function()? isStopped,
      String key = 'key-1',
    }) {
      var i = 0;
      return http.runWithClient(
        () => GarmentRecommendationService().completeOutfit(
          idempotencyKey: key,
          garmentIds: const [12],
          excludeGarmentIds: const [3, 4],
          isStopped: isStopped,
        ),
        () => MockClient((request) async {
          requests.add(request);
          sentAt.add(clock.difference(start));
          clock = clock.add(requestTakes);
          final answer = answers[i < answers.length ? i++ : answers.length - 1];
          if (answer is http.Response) return answer;
          throw answer;
        }),
      );
    }

    test('sends the key as a header', () async {
      await send([ok()]);
      expect(requests.single.headers['Idempotency-Key'], 'key-1');
      await pumpEventQueue();
      expect(balanceReads, 1);
    });

    test('two operations with the same body are two keys, each sent as '
        'its own request (never merged)', () async {
      await send([ok()], key: 'op-a');
      await send([ok()], key: 'op-b');
      expect(requests.map((r) => r.headers['Idempotency-Key']), [
        'op-a',
        'op-b',
      ]);
      expect(requests.map((r) => r.body).toSet(), hasLength(1));
    });

    test('409 IN_PROGRESS resends the same key and body until it lands; the '
        'balance is re-read once', () async {
      final running = error(409, 'OUTFIT_ADVICE_IN_PROGRESS');
      final advice = await send([running, running, ok()]);
      expect(advice.garmentIds, [1, 2]);
      expect(requests, hasLength(3));
      expect(requests.map((r) => r.headers['Idempotency-Key']).toSet(), {
        'key-1',
      });
      expect(requests.map((r) => r.body).toSet(), hasLength(1));
      await pumpEventQueue();
      expect(balanceReads, 1);
    });

    const s = Duration(seconds: 1);

    test('resends after 2, 2, 4, 6, 8, then 10 s', () async {
      final running = error(409, 'OUTFIT_ADVICE_IN_PROGRESS');
      await send([...List.filled(8, running), ok()]);
      expect(pauses, [
        s * 2,
        s * 2,
        s * 4,
        s * 6,
        s * 8,
        s * 10,
        s * 10,
        s * 10,
      ]);
      expect(requests, hasLength(9));
    });

    test('jitter only lengthens a pause, by at most 20%', () async {
      random.value = 0.999;
      final running = error(409, 'OUTFIT_ADVICE_IN_PROGRESS');
      await send([...List.filled(6, running), ok()]);
      const bases = [2, 2, 4, 6, 8, 10];
      for (var i = 0; i < bases.length; i++) {
        expect(pauses[i], greaterThan(s * bases[i]));
        expect(pauses[i], lessThanOrEqualTo(s * bases[i] * 1.2));
      }
      final seeded = Random(7);
      for (var i = 0; i < 200; i++) {
        final base = s * bases[min(i, bases.length - 1)];
        final pause = GarmentRecommendationService.resendDelay(i, seeded);
        expect(pause, greaterThanOrEqualTo(base));
        expect(pause, lessThanOrEqualTo(base * 1.2));
      }
    });

    test('a backend still running past ~200 s is an unknown outcome: '
        'nothing is sent at or after the deadline', () async {
      await expectLater(
        send([error(409, 'OUTFIT_ADVICE_IN_PROGRESS')]),
        throwsA(
          isA<OutfitAdviceOutcomeUnknown>().having(
            (e) => e.stopped,
            'stopped',
            isFalse,
          ),
        ),
      );
      // Sent at 0, 2, 4, 8, 14, 22, 32, ..., 192 s; the last pause is cut
      // to the 8 s left.
      expect(requests, hasLength(23));
      expect(sentAt.last, s * 192);
      expect(pauses.last, s * 8);
      expect(clock.difference(start), s * 200);
    });

    test('the requests\' own time counts towards the deadline', () async {
      requestTakes = s * 30;
      await expectLater(
        send([error(409, 'OUTFIT_ADVICE_IN_PROGRESS')]),
        throwsA(isA<OutfitAdviceOutcomeUnknown>()),
      );
      // 0, 32, 64, 98, 134, 172 s; the 6th reply comes at 202 s.
      expect(sentAt, [0, 32, 64, 98, 134, 172].map((v) => s * v));
      expect(sentAt.last, lessThan(s * 200));
    });

    test('a pause never runs past the deadline (jitter included)', () async {
      random.value = 0.999;
      await expectLater(
        send([error(409, 'OUTFIT_ADVICE_IN_PROGRESS')]),
        throwsA(isA<OutfitAdviceOutcomeUnknown>()),
      );
      expect(clock.difference(start), s * 200);
      expect(sentAt.every((t) => t < s * 200), isTrue);
    });

    test('a 200 answers at once: no pause', () async {
      await send([ok()]);
      expect(pauses, isEmpty);
    });

    test('a stop (Stop Waiting, or the page left) during a pause sends '
        'nothing more', () async {
      var stopped = false;
      final future = send([
        error(409, 'OUTFIT_ADVICE_IN_PROGRESS'),
        error(409, 'OUTFIT_ADVICE_IN_PROGRESS'),
        ok(),
      ], isStopped: () => stopped);
      await Future.doWhile(() async {
        await Future<void>.delayed(Duration.zero);
        return requests.length < 2;
      });
      stopped = true;
      await expectLater(
        future,
        throwsA(
          isA<OutfitAdviceOutcomeUnknown>().having(
            (e) => e.stopped,
            'stopped',
            isTrue,
          ),
        ),
      );
      expect(requests, hasLength(2));
      await pumpEventQueue();
      expect(balanceReads, 1);
    });

    test('Stop Waiting ends the resends', () async {
      var stopped = false;
      final future = send([
        error(409, 'OUTFIT_ADVICE_IN_PROGRESS'),
      ], isStopped: () => stopped);
      stopped = true;
      await expectLater(
        future,
        throwsA(
          isA<OutfitAdviceOutcomeUnknown>().having(
            (e) => e.stopped,
            'stopped',
            isTrue,
          ),
        ),
      );
      expect(requests, hasLength(1));
    });

    test('a lost reply is not resent before the backend has shown it '
        'honours the key (an older backend would charge again)', () async {
      for (final lost in <Object>[
        TimeoutException('t'),
        http.ClientException('dropped'),
        error(504, null),
        error(502, null),
      ]) {
        requests.clear();
        await expectLater(
          send([lost, ok()]),
          throwsA(isA<OutfitAdviceOutcomeUnknown>()),
        );
        expect(requests, hasLength(1), reason: '$lost');
        expect(pauses, isEmpty, reason: '$lost');
      }
    });

    test('a lost reply after a 409 IN_PROGRESS is resent under the same '
        'key', () async {
      final advice = await send([
        error(409, 'OUTFIT_ADVICE_IN_PROGRESS'),
        TimeoutException('t'),
        ok(),
      ]);
      expect(advice.garmentIds, [1, 2]);
      expect(requests, hasLength(3));
      expect(requests.map((r) => r.headers['Idempotency-Key']).toSet(), {
        'key-1',
      });
    });

    for (final (status, code) in [
      (409, 'IDEMPOTENCY_KEY_REUSED'),
      (500, 'OUTFIT_ADVICE_FAILED'),
      (504, 'OUTFIT_ADVICE_EXPIRED'),
      (402, 'INSUFFICIENT_POINTS'),
      (400, 'VALIDATION_ERROR'),
      (422, 'UNPROCESSABLE'),
    ]) {
      test('$status $code is final: no resend, balance re-read', () async {
        await expectLater(
          send([error(status, code), ok()]),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'status', status)
                .having((e) => e.errorCode, 'code', code),
          ),
        );
        expect(requests, hasLength(1));
        expect(pauses, isEmpty);
        await pumpEventQueue();
        expect(balanceReads, 1);
      });
    }

    test('a sign-in while it waits stops it before the next resend', () async {
      final expectation = expectLater(
        send([error(409, 'OUTFIT_ADVICE_IN_PROGRESS'), ok()]),
        throwsA(isA<SessionChangedException>()),
      );
      await Future.doWhile(() async {
        await Future<void>.delayed(Duration.zero);
        return requests.isEmpty;
      });
      await AuthStorage.startSession(
        accessToken: 'access-B',
        refreshToken: 'refresh-B',
      );
      await expectation;
      expect(requests, hasLength(1));
    });
  });
}
