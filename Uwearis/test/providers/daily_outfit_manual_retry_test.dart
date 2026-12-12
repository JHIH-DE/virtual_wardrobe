import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import '../helpers/seeded_notifiers.dart';

// The user's pull to refresh (refresh(userInitiated: true)) and midnight
// passing mid-request. A pull lets only a transiently failed generate run
// again; nothing automatic does.

Map<String, dynamic> _option(int id) => {
  'outfit_id': id,
  'group_id': id,
  'group_type': 'general',
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'garment_ids': [id * 10],
  'temperature_fit': 'comfortable',
};

Map<String, dynamic> _day(List<int> ids, {bool refresh = false, String? ctx}) =>
    {
      'temperature_source': 'forecast',
      'felt_temperature_c': 19.75,
      'temperature_status': ids.isEmpty ? null : 'comfortable',
      'refresh_required': refresh,
      'refresh_reason': refresh ? 'temperature_changed' : null,
      'refresh_context': refresh ? ctx : null,
      'outfits': [for (final id in ids) _option(id)],
    };

http.Response _fail(int status, String? code) => jsonResponse({
  'success': false,
  'message': 'x',
  'data': null,
  'error_code': code,
  if (code == 'INSUFFICIENT_OUTFIT_DATA')
    'params': {
      'required': 3,
      'available': 0,
      'reason': 'temperature',
      'felt_temperature_c': 15.0,
      'need': 'warmer',
    },
}, status: status);

/// Answers GET per date (`yyyy-MM-dd`), and generate with the next queued
/// answer: a day (stored for that date), an http.Response, or an Object
/// to throw.
class _Backend {
  final days = <String, Map<String, dynamic>?>{};
  final generateAnswers = <Object>[];

  /// Stored for its date after a generate instead of the generate's own
  /// answer, when set (a backend still asking for a re-pick).
  Map<String, dynamic>? storeAfterGenerate;
  final generatedDates = <String>[];
  final readDates = <String>[];
  Completer<void>? holdGet;

  /// Thrown by the next GET instead of answering.
  Object? failGet;
  Completer<void>? holdGenerate;

  MockClient get client => MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/daily_outfits/generate')) {
      final date =
          (jsonDecode(request.body) as Map<String, dynamic>)['date'] as String;
      generatedDates.add(date);
      final answer = generateAnswers.isEmpty
          ? _day([1, 2, 3])
          : generateAnswers.removeAt(0);
      await holdGenerate?.future;
      if (answer is http.Response) return answer;
      if (answer is! Map<String, dynamic>) throw answer;
      days[date] = storeAfterGenerate ?? answer;
      return jsonResponse(envelope({'id': 1, ...answer}));
    }
    if (path.contains('/daily_outfits/')) {
      final date = path.split('/').last;
      readDates.add(date);
      await holdGet?.future;
      final failure = failGet;
      failGet = null;
      if (failure != null) throw failure;
      return jsonResponse(envelope(days[date]));
    }
    return jsonResponse(envelope(null), status: 404);
  });
}

final _outfits = [
  for (final id in [1, 2, 3, 4, 5, 6])
    Outfit(id: id, groupId: id, imageUrl: 'https://example.com/$id.jpg'),
];

var _clock = DateTime(2026, 12, 12, 9);
const _today = '2026-12-12';
const _tomorrow = '2026-12-13';

Future<void> _run(
  _Backend backend,
  Future<void> Function(ProviderContainer c, List<AsyncValue<DailyOutfitPlan>>)
  body, {
  bool awaitBuild = true,
}) {
  return http.runWithClient(() async {
    final container = ProviderContainer(
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(_outfits)),
        tripDetailProvider.overrideWithBuild(
          (_, _) => const TripOutfitCollection(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final states = <AsyncValue<DailyOutfitPlan>>[];
    container.listen(dailyOutfitProvider, (_, next) => states.add(next));
    if (awaitBuild) {
      await container.read(dailyOutfitProvider.future);
      await pumpEventQueue();
    }
    await body(container, states);
  }, () => backend.client);
}

DailyOutfitNotifier _daily(ProviderContainer c) =>
    c.read(dailyOutfitProvider.notifier);

List<int> _ids(ProviderContainer c) =>
    c.read(dailyOutfitProvider).value!.map((o) => o.id).toList();

Future<void> _pull(ProviderContainer c) =>
    _daily(c).refresh(userInitiated: true);

/// Every automatic path: Home's resume / day change / timer (refresh),
/// its first frame (refreshIfNeeded) and a weather reading.
Future<void> _automatic(ProviderContainer c) async {
  await _daily(c).refresh();
  await _daily(c).refreshIfNeeded();
  WeatherNotifier.debugAnnounceFreshReading();
  await pumpEventQueue();
}

void main() {
  setUp(() {
    setUpFakeAuth();
    _clock = DateTime(2026, 12, 12, 9);
    DailyOutfitNotifier.now = () => _clock;
    DailyOutfitNotifier.weatherRecheckInterval = Duration.zero;
  });
  tearDown(() {
    DailyOutfitNotifier.now = DateTime.now;
    DailyOutfitNotifier.weatherRecheckInterval = const Duration(minutes: 15);
  });

  final transient = <String, Object>{
    'no connection': const SocketException('offline'),
    'dropped': http.ClientException('dropped'),
    'timeout': TimeoutException('t'),
    '500': _fail(500, null),
    '503': _fail(503, null),
  };

  group('a failed first generate (no plan yet)', () {
    transient.forEach((name, failure) {
      test('$name: only a pull generates again', () async {
        final backend = _Backend()..generateAnswers.add(failure);
        await _run(backend, (c, _) async {
          expect(backend.generatedDates, [_today]);
          expect(_ids(c), isEmpty);

          await _automatic(c);
          expect(backend.generatedDates, [_today]);

          await _pull(c);
          expect(backend.generatedDates, [_today, _today]);
          expect(_ids(c), [1, 2, 3]);

          // Done: a pull now only reads.
          final reads = backend.readDates.length;
          await _pull(c);
          expect(backend.generatedDates, hasLength(2));
          expect(backend.readDates.length, reads + 1);
        });
      });
    });

    test('422: a pull reads again but never generates', () async {
      final backend = _Backend()
        ..generateAnswers.add(_fail(422, 'INSUFFICIENT_OUTFIT_DATA'));
      await _run(backend, (c, _) async {
        expect(c.read(dailyOutfitProvider).value!.shortage, isNotNull);
        final reads = backend.readDates.length;
        await _pull(c);
        await _pull(c);
        expect(backend.generatedDates, [_today]);
        expect(backend.readDates.length, reads + 2);
        expect(c.read(dailyOutfitProvider).value!.shortage, isNotNull);
      });
    });

    test('another 4xx is final: a pull never generates', () async {
      final backend = _Backend()
        ..generateAnswers.add(_fail(400, 'VALIDATION_ERROR'));
      await _run(backend, (c, _) async {
        await _pull(c);
        expect(backend.generatedDates, [_today]);
      });
    });

    test('a pull that fails again leaves it to the next pull', () async {
      final backend = _Backend()
        ..generateAnswers.addAll([
          const SocketException('offline'),
          TimeoutException('t'),
        ]);
      await _run(backend, (c, _) async {
        await _pull(c);
        expect(backend.generatedDates, hasLength(2));
        await _automatic(c);
        expect(backend.generatedDates, hasLength(2));
        await _pull(c);
        expect(backend.generatedDates, hasLength(3));
        expect(_ids(c), [1, 2, 3]);
      });
    });

    test('pulls in a row share one pass and one generate', () async {
      final backend = _Backend()
        ..generateAnswers.add(const SocketException('offline'));
      await _run(backend, (c, _) async {
        final reads = backend.readDates.length;
        backend.holdGet = Completer<void>();
        final pulls = [_pull(c), _pull(c), _pull(c)];
        await pumpEventQueue();
        backend.holdGet!.complete();
        backend.holdGet = null;
        await Future.wait(pulls);
        expect(backend.generatedDates, [_today, _today]);
        // The running pass plus at most one queued behind it.
        expect(backend.readDates.length - reads, inInclusiveRange(1, 2));
      });
    });

    test('a pull while a generate is still out sends no second one', () async {
      final backend = _Backend()
        ..generateAnswers.addAll([
          const SocketException('offline'),
          _day([1, 2, 3]),
        ]);
      await _run(backend, (c, _) async {
        backend.holdGenerate = Completer<void>();
        final first = _pull(c);
        await pumpEventQueue();
        expect(backend.generatedDates, hasLength(2));
        final second = _pull(c);
        await pumpEventQueue();
        backend.holdGenerate!.complete();
        backend.holdGenerate = null;
        await Future.wait([first, second]);
        expect(backend.generatedDates, hasLength(2));
        expect(_ids(c), [1, 2, 3]);
      });
    });
  });

  group('a re-pick the backend asked for (refresh_required)', () {
    for (final ctx in ['ctx-1', null]) {
      final label = ctx == null ? 'no context' : 'context';
      transient.forEach((name, failure) {
        test('$label, $name: options stay; only a pull re-picks', () async {
          final backend = _Backend()
            ..days[_today] = _day([1, 2], refresh: true, ctx: ctx)
            ..generateAnswers.add(failure);
          await _run(backend, (c, states) async {
            expect(backend.generatedDates, [_today]);
            expect(_ids(c), [1, 2]);

            await _automatic(c);
            expect(backend.generatedDates, [_today]);

            states.clear();
            backend.generateAnswers.add(_day([4, 5, 6]));
            await _pull(c);
            expect(backend.generatedDates, [_today, _today]);
            expect(_ids(c), [4, 5, 6]);
            // In place: the options never left the screen.
            expect(states.every((s) => !s.isLoading && s.hasValue), isTrue);
            expect(states.first.value!.map((o) => o.id), [1, 2]);
          });
        });
      });
    }

    test('a re-pick that succeeded is not repeated by a pull, though the '
        'backend still asks under that context', () async {
      final backend = _Backend()
        ..days[_today] = _day([1, 2], refresh: true, ctx: 'ctx-1')
        ..storeAfterGenerate = _day([4, 5], refresh: true, ctx: 'ctx-1')
        ..generateAnswers.add(_day([4, 5]));
      await _run(backend, (c, _) async {
        expect(backend.generatedDates, [_today]);
        await _pull(c);
        await _pull(c);
        expect(backend.generatedDates, [_today]);
        expect(_ids(c), [4, 5]);
      });
    });

    test('a refused re-pick (422) is not retried by a pull', () async {
      final backend = _Backend()
        ..days[_today] = _day([1, 2], refresh: true, ctx: 'ctx-1')
        ..generateAnswers.add(_fail(422, 'INSUFFICIENT_OUTFIT_DATA'));
      await _run(backend, (c, _) async {
        final reads = backend.readDates.length;
        await _pull(c);
        expect(backend.generatedDates, [_today]);
        expect(backend.readDates.length, reads + 1);
        expect(_ids(c), [1, 2]);
      });
    });

    test('a new context is a new re-pick, pull or not', () async {
      final backend = _Backend()
        ..days[_today] = _day([1, 2], refresh: true, ctx: 'ctx-1')
        ..generateAnswers.add(_fail(422, 'INSUFFICIENT_OUTFIT_DATA'));
      await _run(backend, (c, _) async {
        backend.days[_today] = _day([1, 2], refresh: true, ctx: 'ctx-2');
        await _daily(c).refresh();
        expect(backend.generatedDates, [_today, _today]);
      });
    });

    test('a pull on a plan that fits shows no loading and sends no '
        'generate; the indicator\'s future completes', () async {
      final backend = _Backend()..days[_today] = _day([1, 2, 3]);
      await _run(backend, (c, states) async {
        states.clear();
        await _pull(c).timeout(const Duration(seconds: 5));
        expect(backend.generatedDates, isEmpty);
        expect(states.every((s) => !s.isLoading), isTrue);
        expect(_ids(c), [1, 2, 3]);
      });
    });

    test(
      'a pull that fails to read keeps today\'s options and completes',
      () async {
        final backend = _Backend()..days[_today] = _day([1, 2, 3]);
        await _run(backend, (c, _) async {
          backend.failGet = const SocketException('offline');
          await _pull(c).timeout(const Duration(seconds: 5));
          final state = c.read(dailyOutfitProvider);
          expect(state.isLoading, isFalse);
          expect(state.hasError, isTrue);
          expect(_ids(c), [1, 2, 3]);
        });
      },
    );
  });

  group('midnight', () {
    test('a GET sent before midnight that answers after it: the new day is '
        'read and the old answer is never shown', () async {
      final backend = _Backend()
        ..days[_today] = _day([1, 2, 3])
        ..days[_tomorrow] = _day([4, 5, 6]);
      await _run(backend, (c, states) async {
        _clock = DateTime(2026, 12, 12, 23, 59, 59);
        backend.days[_today] = _day([1, 2]);
        backend.holdGet = Completer<void>();
        states.clear();
        final pass = _daily(c).refresh();
        await pumpEventQueue();
        _clock = DateTime(2026, 12, 13, 0, 0, 1);
        backend.holdGet!.complete();
        backend.holdGet = null;
        await pass;
        expect(backend.readDates.sublist(backend.readDates.length - 2), [
          _today,
          _tomorrow,
        ]);
        expect(_ids(c), [4, 5, 6]);
        expect(
          states
              .where((s) => s.hasValue && !s.isLoading)
              .map((s) => s.value!.map((o) => o.id).toList()),
          everyElement(isNot([1, 2])),
        );
      });
    });

    test('a first read across midnight also ends on the new day', () async {
      _clock = DateTime(2026, 12, 12, 23, 59, 59);
      final backend = _Backend()
        ..days[_today] = _day([1, 2, 3])
        ..days[_tomorrow] = _day([4, 5, 6])
        ..holdGet = Completer<void>();
      await _run(backend, awaitBuild: false, (c, _) async {
        c.read(dailyOutfitProvider);
        await pumpEventQueue();
        _clock = DateTime(2026, 12, 13, 0, 0, 1);
        backend.holdGet!.complete();
        backend.holdGet = null;
        await c.read(dailyOutfitProvider.future);
        await pumpEventQueue();
        expect(backend.readDates, [_today, _tomorrow]);
        expect(_ids(c), [4, 5, 6]);
      });
    });

    test('a generate sent before midnight that answers after it: the new '
        'day gets exactly one generate of its own', () async {
      final backend = _Backend()..days[_today] = _day([1, 2, 3]);
      await _run(backend, (c, states) async {
        _clock = DateTime(2026, 12, 12, 23, 59, 59);
        backend.days[_today] = null;
        backend.generateAnswers.addAll([
          _day([1, 2]),
          _day([4, 5, 6]),
        ]);
        backend.holdGenerate = Completer<void>();
        states.clear();
        final pass = _daily(c).refresh();
        await pumpEventQueue();
        expect(backend.generatedDates, [_today]);
        _clock = DateTime(2026, 12, 13, 0, 0, 1);
        backend.holdGenerate!.complete();
        backend.holdGenerate = null;
        await pass;
        expect(backend.generatedDates, [_today, _tomorrow]);
        expect(_ids(c), [4, 5, 6]);
        expect(
          states
              .where((s) => s.hasValue && !s.isLoading)
              .map((s) => s.value!.map((o) => o.id).toList()),
          everyElement(isNot([1, 2])),
        );

        await _automatic(c);
        await _pull(c);
        expect(backend.generatedDates, [_today, _tomorrow]);
      });
    });

    test('yesterday\'s guards (a refusal, a context) never hold back the new '
        'day', () async {
      final backend = _Backend()
        ..days[_today] = _day([1, 2], refresh: true, ctx: 'same')
        ..generateAnswers.addAll([
          _fail(422, 'INSUFFICIENT_OUTFIT_DATA'),
          _fail(422, 'INSUFFICIENT_OUTFIT_DATA'),
        ]);
      await _run(backend, (c, _) async {
        // And an empty-plan refusal for today too.
        backend.days[_today] = null;
        await _daily(c).refresh();
        expect(backend.generatedDates, [_today, _today]);

        _clock = DateTime(2026, 12, 13, 8);
        // The backend's context is opaque: the same string on a new day.
        backend.days[_tomorrow] = _day([1, 2], refresh: true, ctx: 'same');
        backend.generateAnswers.add(_day([4, 5, 6]));
        await _daily(c).refresh();
        expect(backend.generatedDates, [_today, _today, _tomorrow]);
        expect(_ids(c), [4, 5, 6]);
      });
    });
  });
}
