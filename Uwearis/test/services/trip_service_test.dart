import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/utils/idempotency_key.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/core/services/points_service.dart';
import 'package:uwearis/core/services/trip_service.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/location_result.dart';
import 'package:uwearis/data/packing_analysis.dart';
import 'package:uwearis/data/trip.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/trip_plans';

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

TripLeg _leg() => TripLeg(
  location: LocationResult(
    name: 'Tokyo',
    latitude: 35.68,
    longitude: 139.69,
    timezone: 'Asia/Tokyo',
  ),
  dateRange: DateTimeRange(
    start: DateTime(2026, 10, 1),
    end: DateTime(2026, 10, 3),
  ),
);

void main() {
  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
  });

  group('createTrip', () {
    test('POSTs name/legs/activity and returns the new id', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({'id': 9}));
      });

      final id = await http.runWithClient(
        () => TripService().createTrip(
          name: 'Japan Trip',
          legs: [_leg()],
          activities: ['outdoor'],
        ),
        () => client,
      );

      expect(id, 9);
      expect(captured.method, 'POST');
      expect(captured.url.toString(), _base);
      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload['name'], 'Japan Trip');
      expect(payload['activity'], ['outdoor']);
      expect((payload['legs'] as List), hasLength(1));
      expect(payload.containsKey('days'), isFalse);
    });

    test('includes days only when explicitly passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({'id': 1}));
      });

      await http.runWithClient(
        () => TripService().createTrip(
          name: 'Trip',
          legs: [_leg()],
          activities: const [],
          days: [
            {'date': '2026-10-01', 'activity': 'outdoor'},
          ],
        ),
        () => client,
      );

      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload['days'], [
        {'date': '2026-10-01', 'activity': 'outdoor'},
      ]);
    });

    test('throws when the response has no id', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({})),
      );
      await expectLater(
        http.runWithClient(
          () => TripService().createTrip(
            name: 'Trip',
            legs: [_leg()],
            activities: const [],
          ),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    // A JSON encoder can serialize the new id as a float (9.0).
    test('accepts an id returned as a float', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({'id': 9.0})),
      );

      final id = await http.runWithClient(
        () => TripService().createTrip(
          name: 'Trip',
          legs: [_leg()],
          activities: const [],
        ),
        () => client,
      );

      expect(id, 9);
    });
  });

  group('updateTrip', () {
    test('only sends the fields that were actually passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(
        () => TripService().updateTrip(9, name: 'Renamed Trip'),
        () => client,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.toString(), '$_base/9');
      expect(jsonDecode(captured.body), {'name': 'Renamed Trip'});
    });
  });

  group('getTrips', () {
    test('GETs the base url and parses items into Trips', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'items': [
              {
                'id': 1,
                'name': 'Trip A',
                'legs': [
                  {
                    'location': 'Tokyo',
                    'latitude': 35.68,
                    'longitude': 139.69,
                    'timezone': 'Asia/Tokyo',
                    'start_date': '2026-10-01',
                    'end_date': '2026-10-03',
                  },
                ],
              },
            ],
          }),
        );
      });

      final trips = await http.runWithClient(
        () => TripService().getTrips(),
        () => client,
      );

      expect(captured.url.toString(), _base);
      expect(trips, hasLength(1));
      expect(trips.single.name, 'Trip A');
    });
  });

  Map<String, dynamic> collection({List<Map<String, dynamic>>? outfits}) => {
    'trip_id': 9,
    'total_days': 3,
    'suggested_outfit_count': {'min': 3, 'max': 3},
    'suitcase_items': [
      {'garment_id': 1, 'name': 'Tee', 'category': 'Top'},
    ],
    'outfits':
        outfits ??
        [
          {
            'id': 5,
            'source': 'saved_outfit',
            'source_outfit_id': 40,
            'garments': [
              {'garment_id': 1, 'category': 'Top'},
            ],
          },
        ],
    'saved_candidates': [],
  };

  /// Captures the one request and answers with [collection].
  Future<(http.Request, T)> capture<T>(
    Future<T> Function() call, {
    Map<String, dynamic>? body,
  }) async {
    late http.Request captured;
    final result = await http.runWithClient(
      call,
      () => MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(body ?? collection()));
      }),
    );
    return (captured, result);
  }

  group('trip outfit collection', () {
    test(
      'getTripOutfits GETs /{id}/outfits and parses the collection',
      () async {
        final (req, c) = await capture(() => TripService().getTripOutfits(9));
        expect(req.method, 'GET');
        expect(req.url.toString(), '$_base/9/outfits');
        expect(c.outfits.single.sourceOutfitId, 40);
        expect(c.suitcaseIds, {1});
      },
    );

    test(
      'syncTripOutfits POSTs /{id}/outfits/sync and parses the collection',
      () async {
        final (req, c) = await capture(() => TripService().syncTripOutfits(9));
        expect(req.method, 'POST');
        expect(req.url.toString(), '$_base/9/outfits/sync');
        expect(c.outfits.single.sourceOutfitId, 40);
      },
    );

    test('clearTrip POSTs /{id}/clear and parses the collection', () async {
      final (req, c) = await capture(() => TripService().clearTrip(9));
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/9/clear');
      expect(c.outfits, hasLength(1));
    });

    test('addTripOutfitFromSaved POSTs the version id', () async {
      final (req, c) = await capture(
        () => TripService().addTripOutfitFromSaved(9, outfitId: 40),
      );
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/9/outfits/from-saved');
      expect(jsonDecode(req.body), {'outfit_id': 40});
      expect(c.outfits, hasLength(1));
    });

    test('createTripOutfit POSTs garment_ids', () async {
      final (req, _) = await capture(
        () => TripService().createTripOutfit(9, garmentIds: [1, 2, 3]),
      );
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/9/outfits');
      expect(jsonDecode(req.body), {
        'garment_ids': [1, 2, 3],
      });
    });

    test('updateTripOutfit PATCHes only the fields passed', () async {
      final (pinReq, _) = await capture(
        () =>
            TripService().updateTripOutfit(9, tripOutfitId: 5, isPinned: true),
      );
      expect(pinReq.method, 'PATCH');
      expect(pinReq.url.toString(), '$_base/9/outfits/5');
      expect(jsonDecode(pinReq.body), {'is_pinned': true});

      final (editReq, _) = await capture(
        () => TripService().updateTripOutfit(
          9,
          tripOutfitId: 5,
          garmentIds: [1, 2],
        ),
      );
      expect(jsonDecode(editReq.body), {
        'garment_ids': [1, 2],
      });
    });

    test('removeTripOutfit DELETEs the trip outfit path', () async {
      final (req, _) = await capture(
        () => TripService().removeTripOutfit(9, tripOutfitId: 5),
      );
      expect(req.method, 'DELETE');
      expect(req.url.toString(), '$_base/9/outfits/5');
    });

    test('generateTripOutfits sends the mode and reads the counts', () async {
      final (req, result) = await capture(
        () => TripService().generateTripOutfits(
          9,
          mode: TripOutfitGenerateMode.refresh,
        ),
        body: {
          ...collection(),
          'ai_added_count': 2,
          'replaced_count': 2,
          'ai_status': 'ok',
        },
      );
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/9/outfits/generate');
      expect(jsonDecode(req.body), {'mode': 'refresh'});
      expect(result.aiAddedCount, 2);
      expect(result.aiStatus, TripOutfitAiStatus.ok);
      expect(result.replacedCount, 2);
    });

    // Throwing TimeoutException from the MockClient stands in for .timeout()
    // firing.
    test('a stalled generation has an unknown outcome', () async {
      await expectLater(
        http.runWithClient(
          () => TripService().generateTripOutfits(
            9,
            mode: TripOutfitGenerateMode.plan,
          ),
          () => MockClient((request) async {
            throw TimeoutException('simulated slow generation');
          }),
        ),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
    });

    test('tryOnTripOutfit POSTs the try-on path', () async {
      final (req, _) = await capture(
        () => TripService().tryOnTripOutfit(9, tripOutfitId: 5),
      );
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/9/outfits/5/try-on');
    });

    test('an error envelope surfaces as ApiException with its code', () async {
      await expectLater(
        http.runWithClient(
          () => TripService().addTripOutfitFromSaved(9, outfitId: 40),
          () => MockClient(
            (request) async => _jsonResponse({
              'success': false,
              'message': 'dup',
              'data': null,
              'error_code': 'TRIP_OUTFIT_ALREADY_ADDED',
            }, status: 409),
          ),
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            'TRIP_OUTFIT_ALREADY_ADDED',
          ),
        ),
      );
    });
  });

  group('suitcase items', () {
    test(
      'addSuitcaseItems POSTs garment_ids and returns the suitcase',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({
              'suitcase_items': [
                {'garment_id': 55, 'name': 'Tee', 'category': 'Top'},
                {'garment_id': 56, 'name': 'Jeans', 'category': 'Bottom'},
              ],
            }),
          );
        });

        final suitcase = await http.runWithClient(
          () => TripService().addSuitcaseItems(9, garmentIds: [55, 56]),
          () => client,
        );

        expect(captured.method, 'POST');
        expect(captured.url.toString(), '$_base/9/suitcase-items');
        expect(jsonDecode(captured.body), {
          'garment_ids': [55, 56],
        });
        expect(suitcase.map((g) => g.id), [55, 56]);
        expect(suitcase.first.category, GarmentCategory.top);
      },
    );

    test('removeSuitcaseItem DELETEs the garment-specific path', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({'affected_options': []}));
      });

      await http.runWithClient(
        () => TripService().removeSuitcaseItem(9, garmentId: 55),
        () => client,
      );

      expect(captured.method, 'DELETE');
      expect(captured.url.toString(), '$_base/9/suitcase-items/55');
    });
  });

  group('deleteTrip', () {
    test('DELETEs /{id}', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(() => TripService().deleteTrip(9), () => client);

      expect(captured.method, 'DELETE');
      expect(captured.url.toString(), '$_base/9');
    });
  });

  group('packing analysis', () {
    test(
      'analyzeTrip POSTs to packing-analysis and parses the analysis',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({
              'overall_advice': 'Pack light.',
              'categories': [
                {
                  'category': 'Top',
                  'recommended_quantity': 3,
                  'suggested_garment_ids': [7, 8],
                  'reasoning': ['line one', 'line two'],
                },
                {'category': 'Shoes', 'recommended_quantity': 2},
              ],
            }),
          );
        });

        final analysis = await http.runWithClient(
          () => TripService().analyzeTrip(9),
          () => client,
        );

        expect(captured.method, 'POST');
        expect(captured.url.toString(), '$_base/9/packing-analysis');
        expect(analysis.overallAdvice, 'Pack light.');
        expect(analysis.recommendedTotal, 5);
        final top = analysis.forCategory(GarmentCategory.top)!;
        expect(top.recommendedQuantity, 3);
        expect(top.suggestedGarmentIds, {7, 8});
        expect(top.reasoning, 'line one\nline two');
      },
    );

    test('getTripSuggestion GETs the same packing-analysis path', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({'overall_advice': 'Pack light.'}));
      });

      final analysis = await http.runWithClient(
        () => TripService().getTripSuggestion(9),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.toString(), '$_base/9/packing-analysis');
      expect(analysis!.categories, isEmpty);
      expect(analysis.recommendedTotal, 0);
    });

    test('getTripSuggestion is null when no analysis is stored', () async {
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'success': false,
            'message': 'not found',
            'data': null,
            'error_code': 'PACKING_ANALYSIS_NOT_FOUND',
          }),
          404,
        ),
      );
      final analysis = await http.runWithClient(
        () => TripService().getTripSuggestion(9),
        () => client,
      );
      expect(analysis, isNull);
    });

    test('getTripSuggestion still throws on any other 404', () async {
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'success': false,
            'message': 'not found',
            'data': null,
            'error_code': 'TRIP_NOT_FOUND',
          }),
          404,
        ),
      );
      await expectLater(
        http.runWithClient(
          () => TripService().getTripSuggestion(9),
          () => client,
        ),
        throwsA(isA<ApiException>()),
      );
    });
  });

  // B2: a retry after a delete whose reply was lost finds the trip gone; the
  // backend then answers 404 TRIP_NOT_FOUND (trip_plans.py delete_trip_plan).
  group('deleteTrip', () {
    Map<String, dynamic> failure(String code) => {
      'success': false,
      'message': 'm',
      'data': null,
      'error_code': code,
    };

    /// Runs deleteTrip(7) against [response]; the refresh endpoint 401s.
    Future<void> delete(
      http.Response Function() response, {
      List<String>? log,
    }) => http.runWithClient(
      () => TripService().deleteTrip(7),
      () => MockClient((request) async {
        log?.add('${request.method} ${request.url}');
        if (request.url.path.endsWith('/auth/refresh')) {
          return _jsonResponse({'success': false}, status: 401);
        }
        return response();
      }),
    );

    test('200: sends DELETE /trip_plans/7 and succeeds', () async {
      final log = <String>[];
      await delete(() => _jsonResponse(_envelope({'id': 7})), log: log);
      expect(log, ['DELETE $_base/7']);
    });

    test('204 with no body: succeeds', () async {
      await delete(() => http.Response('', 204));
    });

    test('404 TRIP_NOT_FOUND: the trip is already gone, so success', () async {
      await delete(() => _jsonResponse(failure('TRIP_NOT_FOUND'), status: 404));
    });

    test(
      'a 404 without TRIP_NOT_FOUND (e.g. no such route) still fails',
      () async {
        await expectLater(
          delete(() => _jsonResponse({'detail': 'Not Found'}, status: 404)),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404),
          ),
        );
        await expectLater(
          delete(
            () => _jsonResponse(failure('GARMENT_NOT_FOUND'), status: 404),
          ),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', 404),
          ),
        );
      },
    );

    test('401 that the refresh cannot recover: AuthExpiredException', () async {
      await expectLater(
        delete(() => _jsonResponse(failure('UNAUTHORIZED'), status: 401)),
        throwsA(isA<AuthExpiredException>()),
      );
    });

    for (final status in [403, 500]) {
      test('$status: not success, an ApiException', () async {
        await expectLater(
          delete(() => _jsonResponse(failure('X'), status: status)),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'status', status),
          ),
        );
      });
    }

    test('a transport error propagates unchanged', () async {
      await expectLater(
        delete(() => throw http.ClientException('offline')),
        throwsA(isA<http.ClientException>()),
      );
    });
  });

  group('keyed trip AI requests', () {
    late DateTime clock;
    late List<http.Request> sent;

    http.Response error(String? code, int status) => _jsonResponse({
      'success': false,
      'message': 'x',
      'data': null,
      'error_code': code,
    }, status: status);
    final packingRunning = error('TRIP_PACKING_IN_PROGRESS', 409);
    final outfitsRunning = error('TRIP_OUTFIT_GENERATION_IN_PROGRESS', 409);
    final analysis = _jsonResponse(
      _envelope({'overall_advice': 'Pack light.'}),
    );
    final generated = _jsonResponse(
      _envelope({
        'outfits': <Object>[],
        'suitcase': <Object>[],
        'ai_added_count': 1,
        'ai_status': 'ok',
      }),
    );

    setUp(() {
      clock = DateTime(2026, 12, 23, 10);
      sent = [];
      TripService.aiNow = () => clock;
      TripService.aiSleep = (d) async => clock = clock.add(d);
      TripService.aiRandom = Random(1);
    });
    tearDown(() {
      TripService.aiNow = DateTime.now;
      TripService.aiSleep = Future<void>.delayed;
      TripService.aiRandom = Random();
    });

    void signIn(String userId) {
      String part(Object json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      setUpFakeAuth(
        accessToken: '${part({'alg': 'none'})}.${part({'sub': userId})}.sig',
      );
    }

    /// Serves [replies] in order (a thrown one is thrown), recording requests.
    Future<T> run<T>(List<Object> replies, Future<T> Function() body) {
      var i = 0;
      final client = MockClient((request) async {
        sent.add(request);
        final reply = replies[min(i++, replies.length - 1)];
        if (reply is Exception) throw reply;
        return reply as http.Response;
      });
      return http.runWithClient(body, () => client);
    }

    String? keyOf(http.Request r) => r.headers['Idempotency-Key'];
    Future<PackingAnalysis> analyze([int trip = 9]) =>
        TripService().analyzeTrip(trip);
    Future<TripOutfitGenerateResult> generate({
      int trip = 9,
      TripOutfitGenerateMode mode = TripOutfitGenerateMode.plan,
    }) => TripService().generateTripOutfits(trip, mode: mode);

    test('every paid request carries a key', () async {
      await run([analysis], analyze);
      await run([generated], generate);
      expect(sent.map(keyOf), everyElement(isNotEmpty));
      expect(keyOf(sent[0]), isNot(keyOf(sent[1])));
    });

    test('a running packing analysis is resent with the same key', () async {
      final result = await run([
        packingRunning,
        packingRunning,
        analysis,
      ], analyze);
      expect(result.overallAdvice, 'Pack light.');
      expect(sent, hasLength(3));
      expect(sent.map(keyOf).toSet(), hasLength(1));
    });

    test(
      'a lost reply after a running answer is resent with the same key',
      () async {
        await run([
          packingRunning,
          TimeoutException('lost'),
          analysis,
        ], analyze);
        expect(sent, hasLength(3));
        expect(sent.map(keyOf).toSet(), hasLength(1));
      },
    );

    test(
      'a first lost reply is not resent, and the next try reuses its key',
      () async {
        await expectLater(
          run([TimeoutException('lost')], analyze),
          throwsA(isA<TripAiOutcomeUnknown>()),
        );
        expect(sent, hasLength(1));
        await run([analysis], analyze);
        expect(keyOf(sent[1]), keyOf(sent[0]));
        // Answered: the next analysis is a new task.
        await run([analysis], analyze);
        expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
      },
    );

    test('a bare gateway 502 counts as a lost reply', () async {
      await expectLater(
        run([error(null, 502)], generate),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      await run([generated], generate);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('a kept key stands for keptKeyMaxAge from when it was made', () async {
      Future<void> lose() => expectLater(
        run([TimeoutException('lost')], analyze),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      final made = clock;
      await lose();
      clock = made.add(keptKeyMaxAge - const Duration(minutes: 1));
      await lose();
      expect(keyOf(sent[1]), keyOf(sent[0]));
      clock = made.add(keptKeyMaxAge);
      await run([analysis], analyze);
      expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
    });

    test(
      'a key kept before the age limit (a bare string) is not reused',
      () async {
        await expectLater(
          run([TimeoutException('lost')], analyze),
          throwsA(isA<TripAiOutcomeUnknown>()),
        );
        final prefs = await SharedPreferences.getInstance();
        final slot = prefs.getKeys().singleWhere(
          (k) => k.startsWith('trip_ai_pending_'),
        );
        await prefs.setString(slot, keyOf(sent.single)!);
        await run([analysis], analyze);
        expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
      },
    );

    test('a landed run seen by the page ends its key', () async {
      await expectLater(
        run([TimeoutException('lost')], analyze),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      await expectLater(
        run([TimeoutException('lost')], generate),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      await TripService().forgetLandedPackingAnalysis(9);
      await TripService().forgetLandedTripOutfits(
        9,
        TripOutfitGenerateMode.plan,
      );
      await run([analysis], analyze);
      await run([generated], generate);
      expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
      expect(keyOf(sent[3]), isNot(keyOf(sent[1])));
    });

    test('the catch-all 500 (INTERNAL_SERVER_ERROR) is unknown and keeps '
        'the key', () async {
      await expectLater(
        run([error('INTERNAL_SERVER_ERROR', 500)], analyze),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      await run([analysis], analyze);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('a bare 500 (no error_code) is unknown and keeps the key', () async {
      await expectLater(
        run([http.Response('Internal Server Error', 500)], analyze),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      await run([analysis], analyze);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('outfit generation\'s 409 (the trip\'s soft lock) is thrown at once, '
        'not waited on, and keeps the key', () async {
      await expectLater(
        run([outfitsRunning, generated], generate),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            'TRIP_OUTFIT_GENERATION_IN_PROGRESS',
          ),
        ),
      );
      expect(sent, hasLength(1));
      expect(clock, DateTime(2026, 12, 23, 10));
      await run([generated], generate);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('outfit generation never resends a lost reply: no 409 proves '
        'its key', () async {
      await expectLater(
        run([TimeoutException('lost'), generated], generate),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      expect(sent, hasLength(1));
      await run([generated], generate);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    group('a kept outfits key answered with insufficient_points', () {
      final noPoints = _jsonResponse(
        _envelope({
          'outfits': <Object>[],
          'suitcase': <Object>[],
          'ai_status': 'insufficient_points',
        }),
      );

      Future<void> loseOutfits() => expectLater(
        run([TimeoutException('lost')], generate),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );

      test('is resent once under a new key', () async {
        await loseOutfits();
        final result = await run([noPoints, generated], generate);
        expect(sent, hasLength(3));
        expect(keyOf(sent[1]), keyOf(sent[0]));
        expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
        expect(result.aiStatus, TripOutfitAiStatus.ok);
        expect(result.aiAddedCount, 1);
      });

      test('is resent only once, even if short again', () async {
        await loseOutfits();
        final result = await run([noPoints], generate);
        expect(sent, hasLength(3));
        expect(result.aiStatus, TripOutfitAiStatus.insufficientPoints);
        // The resend's own answer ends its key too.
        await run([generated], generate);
        expect(keyOf(sent[3]), isNot(keyOf(sent[2])));
      });

      test('counts the first answer\'s saved outfits in: it may have been '
          'the key\'s first run', () async {
        await loseOutfits();
        final result = await run([
          _jsonResponse(
            _envelope({
              'outfits': <Object>[],
              'suitcase': <Object>[],
              'saved_added_count': 2,
              'ai_status': 'insufficient_points',
            }),
          ),
          generated,
        ], generate);
        expect(result.savedAddedCount, 2);
        expect(result.aiAddedCount, 1);
        expect(result.aiStatus, TripOutfitAiStatus.ok);
      });

      test(
        'a resend the backend refuses (402) returns the first answer',
        () async {
          await loseOutfits();
          final result = await run([
            noPoints,
            error('INSUFFICIENT_POINTS', 402),
          ], generate);
          expect(sent, hasLength(3));
          expect(result.aiStatus, TripOutfitAiStatus.insufficientPoints);
        },
      );

      test(
        'a resend with an unknown outcome says so, and keeps its key',
        () async {
          await loseOutfits();
          await expectLater(
            run([noPoints, TimeoutException('lost')], generate),
            throwsA(isA<TripAiOutcomeUnknown>()),
          );
          await run([generated], generate);
          expect(keyOf(sent[3]), keyOf(sent[2]));
        },
      );

      test(
        'a resend answered "still running" says so, and keeps its key',
        () async {
          await loseOutfits();
          await expectLater(
            run([noPoints, outfitsRunning], generate),
            throwsA(
              isA<ApiException>().having(
                (e) => e.errorCode,
                'errorCode',
                'TRIP_OUTFIT_GENERATION_IN_PROGRESS',
              ),
            ),
          );
          await run([generated], generate);
          expect(keyOf(sent[3]), keyOf(sent[2]));
        },
      );

      test('a sign-in after the first answer stops the resend', () async {
        await loseOutfits();
        final sub = PointsService.balanceChanges.listen(
          (_) => AuthStorage.startSession(
            accessToken: 'access-B',
            refreshToken: 'refresh-B',
          ),
        );
        addTearDown(sub.cancel);
        await expectLater(
          run([noPoints, generated], generate),
          throwsA(isA<SessionChangedException>()),
        );
        expect(sent, hasLength(2));
      });

      test('a fresh key\'s insufficient_points is not resent', () async {
        final result = await run([noPoints, generated], generate);
        expect(sent, hasLength(1));
        expect(result.aiStatus, TripOutfitAiStatus.insufficientPoints);
      });

      test('a kept key\'s noNew (maybe charged) is not resent', () async {
        await loseOutfits();
        await run([
          _jsonResponse(
            _envelope({
              'outfits': <Object>[],
              'suitcase': <Object>[],
              'ai_status': 'no_new',
            }),
          ),
          generated,
        ], generate);
        expect(sent, hasLength(2));
      });
    });

    test('still running when the wait ends keeps the key', () async {
      await expectLater(
        run([packingRunning], analyze),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      expect(
        clock.difference(DateTime(2026, 12, 23, 10)),
        lessThanOrEqualTo(TripService.aiWaitBudget),
      );
      final first = keyOf(sent.first);
      expect(sent.length, greaterThan(1));
      expect(sent.map(keyOf), everyElement(first));
      sent.clear();
      await run([analysis], analyze);
      expect(keyOf(sent.single), first);
    });

    test(
      'a 2xx without data may follow the charge: unknown, key kept',
      () async {
        await expectLater(
          run([_jsonResponse(_envelope(null))], analyze),
          throwsA(isA<TripAiOutcomeUnknown>()),
        );
        await run([analysis], analyze);
        expect(keyOf(sent[1]), keyOf(sent[0]));
      },
    );

    for (final (code, status) in [
      ('AI_GENERATION_FAILED', 500),
      ('TRIP_PACKING_EXPIRED', 504),
      ('TRIP_CHANGED_DURING_PACKING', 409),
      ('INSUFFICIENT_POINTS', 402),
      (null, 400),
    ]) {
      test('an answer ($code $status) ends the key', () async {
        await expectLater(
          run([error(code, status)], analyze),
          throwsA(isA<ApiException>()),
        );
        await run([analysis], analyze);
        expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
      });
    }

    test('keys are kept apart per account, trip and task', () async {
      Future<void> lose(Future<Object?> Function() body) => expectLater(
        run([TimeoutException('lost')], body),
        throwsA(isA<TripAiOutcomeUnknown>()),
      );
      signIn('41');
      await lose(analyze); // 0
      await lose(() => analyze(10)); // 1
      await lose(generate); // 2
      await lose(() => generate(mode: TripOutfitGenerateMode.more)); // 3
      signIn('42');
      await lose(analyze); // 4
      expect(sent.map(keyOf).toSet(), hasLength(5));
      signIn('41');
      await run([analysis], analyze); // 5
      expect(keyOf(sent[5]), keyOf(sent[0]));
      await run([generated], generate); // 6
      expect(keyOf(sent[6]), keyOf(sent[2]));
    });

    test(
      'a superseded key shows the stored analysis without a new charge',
      () async {
        final result = await run([
          error('TRIP_PACKING_ANALYSIS_SUPERSEDED', 409),
          _jsonResponse(_envelope({'overall_advice': 'Stored.'})),
        ], analyze);
        expect(result.overallAdvice, 'Stored.');
        expect(sent.map((r) => r.method), ['POST', 'GET']);
      },
    );

    test(
      'a superseded key with nothing stored never charges again by itself',
      () async {
        await expectLater(
          run([
            error('TRIP_PACKING_ANALYSIS_SUPERSEDED', 409),
            error('PACKING_ANALYSIS_NOT_FOUND', 404),
          ], analyze),
          throwsA(isA<PackingAnalysisCleared>()),
        );
        expect(sent.map((r) => r.method), ['POST', 'GET']);
        // The old key is spent: the next (re-confirmed) run is a new task.
        await run([analysis], analyze);
        expect(sent.last.method, 'POST');
        expect(keyOf(sent.last), isNot(keyOf(sent.first)));
      },
    );
  });
}
