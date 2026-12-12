import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/core/services/profile_service.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/temperature_fit.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import '../helpers/seeded_notifiers.dart';

// Weather-driven re-picks (backend outfit_temperature_v2.md §10.1): GET says
// `refresh_required` with an opaque `refresh_context`; the app generates at
// most once per context, keeps the still-valid options meanwhile and on
// failure, and only re-reads (never compares temperatures) on a weather
// reading.

Map<String, dynamic> _option(int id, {String fit = 'comfortable'}) => {
  'outfit_id': id,
  'group_id': id,
  'group_type': 'general',
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'garment_ids': [id * 10],
  'temperature_fit': fit,
};

/// A day as GET or generate returns it.
Map<String, dynamic> _day(
  List<int> ids, {
  bool refresh = false,
  String? context,
  String? reason = 'temperature_changed',
}) => {
  'date': 'today',
  'temperature_source': 'forecast',
  'felt_temperature_c': 19.75,
  'generated_felt_temperature_c': 16.75,
  'generated_temperature_source': 'forecast',
  'temperature_status': ids.isEmpty ? null : 'comfortable',
  'refresh_required': refresh,
  'refresh_reason': refresh ? reason : null,
  'refresh_context': refresh ? context : null,
  'outfits': [for (final id in ids) _option(id)],
};

class _Refusal {
  const _Refusal(this.status, this.body);
  final int status;
  final Map<String, dynamic> body;
}

const _temperatureRefusal = _Refusal(422, {
  'success': false,
  'message': 'none',
  'data': null,
  'error_code': 'INSUFFICIENT_OUTFIT_DATA',
  'params': {
    'required': 3,
    'available': 0,
    'reason': 'temperature',
    'felt_temperature_c': 15.0,
    'need': 'warmer',
  },
});

const _serverError = _Refusal(500, {
  'success': false,
  'message': 'boom',
  'data': null,
  'error_code': null,
});

class _Backend {
  _Backend(this.day);

  /// What GET returns (`data`; null = no plan).
  Map<String, dynamic>? day;

  /// Answers generate: a day (which then becomes [day]), or a [_Refusal].
  Object Function() onGenerate = () => _day([1]);
  final generateBodies = <Map<String, dynamic>>[];
  var gets = 0;

  /// Awaited before a generate answers.
  Completer<void>? holdGenerate;

  MockClient get client => MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/daily_outfits/generate')) {
      generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      final answer = onGenerate();
      await holdGenerate?.future;
      if (answer is _Refusal) {
        return jsonResponse(answer.body, status: answer.status);
      }
      day = answer as Map<String, dynamic>;
      return jsonResponse(envelope({'id': 1, ...day!}));
    }
    if (path.contains('/daily_outfits/')) {
      gets++;
      return jsonResponse(envelope(day));
    }
    if (path.endsWith('/users/me')) {
      return jsonResponse(envelope({'name': 'A', 'temperature_offset_c': 1}));
    }
    return jsonResponse(envelope(null), status: 404);
  });
}

final _outfits = [
  for (final id in [1, 2, 3, 4])
    Outfit(id: id, groupId: id, imageUrl: 'https://example.com/$id.jpg'),
];

Future<void> _run(
  _Backend backend,
  Future<void> Function(ProviderContainer c) body,
) {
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
    container.listen(dailyOutfitProvider, (_, _) {});
    await container.read(dailyOutfitProvider.future);
    await pumpEventQueue();
    await body(container);
  }, () => backend.client);
}

DailyOutfitPlan _plan(ProviderContainer c) =>
    c.read(dailyOutfitProvider).value!;

List<int> _ids(ProviderContainer c) => _plan(c).map((o) => o.id).toList();

/// A weather reading that re-reads today (the recheck interval is 0).
Future<void> _weather() async {
  WeatherNotifier.debugAnnounceFreshReading();
  await pumpEventQueue();
}

void main() {
  setUp(() {
    setUpFakeAuth();
    DailyOutfitNotifier.weatherRecheckInterval = Duration.zero;
  });
  tearDown(() {
    DailyOutfitNotifier.weatherRecheckInterval = const Duration(minutes: 15);
  });

  group('API model', () {
    test('a new GET: refresh fields, both temperatures, outside dropped', () {
      final plan = DailyOutfitPlan.fromJson({
        ..._day([1], refresh: true, context: 'ctx-1'),
        'temperature_c': 25.0,
        'temperature_max_c': 28.0,
        'temperature_min_c': 22.0,
        'generated_temperature_max_c': 24.0,
        'generated_temperature_min_c': 18.0,
        'outfits': [
          _option(1),
          {..._option(2), 'temperature_fit': 'outside'},
        ],
      });
      expect(plan.map((o) => o.id), [1]);
      expect(plan.refreshRequired, isTrue);
      expect(plan.refreshReason, DailyRefreshReason.temperatureChanged);
      expect(plan.refreshContext, 'ctx-1');
      expect(plan.evaluated.meanC, 25.0);
      expect(plan.evaluated.maxC, 28.0);
      expect(plan.evaluated.minC, 22.0);
      expect(plan.evaluated.source, 'forecast');
      expect(plan.evaluated.feltC, 19.75);
      expect(plan.generated.maxC, 24.0);
      expect(plan.generated.minC, 18.0);
      expect(plan.generated.source, 'forecast');
      expect(plan.generated.feltC, 16.75);
    });

    test('outfit_outside parses', () {
      final plan = DailyOutfitPlan.fromJson(
        _day([1], refresh: true, context: 'c', reason: 'outfit_outside'),
      );
      expect(plan.refreshReason, DailyRefreshReason.outfitOutside);
    });

    test('an older backend: no refresh, unknown temperatures', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(1)],
      });
      expect(plan.refreshRequired, isFalse);
      expect(plan.refreshReason, isNull);
      expect(plan.refreshContext, isNull);
      expect(plan.generated.feltC, isNull);
      expect(plan.evaluated.meanC, isNull);
    });

    test('nulls and unexpected values never throw', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(1)],
        'refresh_required': 'yes',
        'refresh_reason': 'tidal_wave',
        'refresh_context': 42,
        'temperature_c': 'warm',
        'temperature_source': 3,
        'generated_felt_temperature_c': null,
      });
      expect(plan.refreshRequired, isFalse);
      expect(plan.refreshReason, isNull);
      expect(plan.refreshContext, isNull);
      expect(plan.evaluated.meanC, isNull);
      expect(plan.evaluated.source, isNull);
    });

    test('an empty context reads as none', () {
      final plan = DailyOutfitPlan.fromJson(
        _day([1], refresh: true, context: ''),
      );
      expect(plan.refreshRequired, isTrue);
      expect(plan.refreshContext, isNull);
    });
  });

  group('refresh_required', () {
    test('false: the plan is shown as is, nothing generated (a manual '
        'temperature, which the backend never refreshes, is this case)', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        await _weather();
        expect(backend.generateBodies, isEmpty);
        expect(_ids(c), [1, 2]);
      });
    });

    test('true: shows the still-valid options at once, then generates once '
        'with allow_partial only, and shows the new plan', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _day([3, 4]))
          ..holdGenerate = Completer<void>();
        await _weather();
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [1], reason: 'the GET options while it generates');

        backend.holdGenerate!.complete();
        await pumpEventQueue();
        expect(_ids(c), [3, 4]);
        expect(_plan(c).refreshRequired, isFalse);
        final body = backend.generateBodies.single;
        expect(body['allow_partial'], isTrue);
        expect(body.containsKey('occasion'), isFalse);
        expect(body.containsKey('temperature_c'), isFalse);
      });
    });

    test('the same context generates only once, even when refused; the '
        'valid options stay', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _temperatureRefusal);
        await _weather();
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [1]);

        await _weather();
        await c.read(dailyOutfitProvider.notifier).refresh();
        await pumpEventQueue();
        expect(backend.gets, greaterThanOrEqualTo(4));
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [1]);
      });
    });

    test('a new context may try again', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _temperatureRefusal);
        await _weather();
        backend.day = _day([1], refresh: true, context: 'ctx-2');
        await _weather();
        expect(backend.generateBodies, hasLength(2));
      });
    });

    test('a failed generate (500) keeps the valid options and is not '
        'retried for that context', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([2], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _serverError);
        await _weather();
        await _weather();
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [2]);
      });
    });

    test('with no valid options left: refused once, then the context guard '
        "— not the empty plan — answers, showing the refusal's reason", () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day(const [], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _temperatureRefusal);
        await _weather();
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c), isEmpty);
        expect(_plan(c).shortage?.need, DailyOutfitNeed.warmer);

        await _weather();
        await c.read(dailyOutfitProvider.notifier).refreshIfNeeded();
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(1));
        expect(
          _plan(c).shortage?.reason,
          DailyOutfitShortageReason.temperature,
        );
      });
    });

    test('with no context: one generate for the day, no more', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day(const [], refresh: true)
          ..onGenerate = (() => _temperatureRefusal);
        await _weather();
        await _weather();
        await c.read(dailyOutfitProvider.notifier).refresh();
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(1));
      });
    });

    test('a changed offset lets the same context try again', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _temperatureRefusal);
        await _weather();
        expect(backend.generateBodies, hasLength(1));

        await ProfileService().updateMyProfile(temperatureOffsetC: 1);
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
      });
    });

    test('an older backend (no refresh fields) behaves as before', () {
      final backend = _Backend({
        'outfits': [_option(1)],
      });
      return _run(backend, (c) async {
        await _weather();
        expect(backend.generateBodies, isEmpty);
        expect(_ids(c), [1]);
      });
    });
  });

  test('on first open, the GET options show while the re-pick runs', () {
    final backend = _Backend(_day([1, 2], refresh: true, context: 'ctx-1'))
      ..onGenerate = (() => _day([3, 4]))
      ..holdGenerate = Completer<void>();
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
      container.listen(dailyOutfitProvider, (_, _) {});
      await pumpEventQueue();
      expect(backend.generateBodies, hasLength(1));
      expect(container.read(dailyOutfitProvider).value?.map((o) => o.id), [
        1,
        2,
      ]);

      backend.holdGenerate!.complete();
      await container.read(dailyOutfitProvider.future);
      await pumpEventQueue();
      expect(_ids(container), [3, 4]);
    }, () => backend.client);
  });

  group('weather readings', () {
    test('one soon after the last read re-reads nothing', () {
      DailyOutfitNotifier.weatherRecheckInterval = const Duration(hours: 1);
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        final gets = backend.gets;
        WeatherNotifier.debugAnnounceFreshReading();
        await pumpEventQueue();
        expect(backend.gets, gets);
      });
    });

    test('a reading ignored for coming too soon does not stick: the next '
        'reading after the interval re-reads and re-picks', () {
      DailyOutfitNotifier.weatherRecheckInterval = const Duration(
        milliseconds: 200,
      );
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        final gets = backend.gets;
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _day([3, 4, 1]));
        WeatherNotifier.debugAnnounceFreshReading();
        await pumpEventQueue();
        expect(backend.gets, gets, reason: 'too soon after the build GET');
        expect(_ids(c), [1, 2]);

        // The weather's own 30-minute staleness brings the next reading.
        await Future<void>.delayed(const Duration(milliseconds: 250));
        WeatherNotifier.debugAnnounceFreshReading();
        await pumpEventQueue();
        expect(backend.gets, gets + 1);
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [3, 4, 1]);
      });
    });

    test('a burst of readings costs at most two reads and one generate', () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _day([3]))
          ..holdGenerate = Completer<void>();
        final gets = backend.gets;
        for (var i = 0; i < 5; i++) {
          WeatherNotifier.debugAnnounceFreshReading();
        }
        await pumpEventQueue();
        backend.holdGenerate!.complete();
        await pumpEventQueue();
        expect(backend.gets - gets, inInclusiveRange(1, 2));
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [3]);
      });
    });

    test('a reading and an offset change together generate once when the '
        're-pick fills the day', () {
      final backend = _Backend(_day([1]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'ctx-1')
          ..onGenerate = (() => _day([2, 3, 4]));
        WeatherNotifier.debugAnnounceFreshReading();
        unawaited(ProfileService().updateMyProfile(temperatureOffsetC: 1));
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(1));
        expect(_ids(c), [2, 3, 4]);
      });
    });
  });

  group('lifecycle', () {
    test("a re-pick landing after a sign-in doesn't reach the next account; "
        "the next account's own context isn't blocked by the first's", () {
      final backend = _Backend(_day([1, 2]));
      return _run(backend, (c) async {
        backend
          ..day = _day([1], refresh: true, context: 'same')
          ..onGenerate = (() => _day([4]))
          ..holdGenerate = Completer<void>();
        await _weather();
        expect(backend.generateBodies, hasLength(1));

        // The next account signs in; its GET asks for a re-pick under the
        // same context string.
        final held = backend.holdGenerate!;
        backend
          ..holdGenerate = null
          ..onGenerate = (() => _day([3]));
        c.invalidate(dailyOutfitProvider);
        await c.read(dailyOutfitProvider.future);
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_ids(c), [3]);

        held.complete();
        await pumpEventQueue();
        expect(_ids(c), [3]);
      });
    });

    test('a weather reading after dispose does nothing', () {
      final backend = _Backend(_day([1, 2]));
      return http.runWithClient(() async {
        final container = ProviderContainer(
          overrides: [
            outfitsProvider.overrideWith(() => SeededOutfitsNotifier(_outfits)),
            tripDetailProvider.overrideWithBuild(
              (_, _) => const TripOutfitCollection(),
            ),
          ],
        );
        container.listen(dailyOutfitProvider, (_, _) {});
        await container.read(dailyOutfitProvider.future);
        final gets = backend.gets;
        container.dispose();
        await _weather();
        expect(backend.gets, gets);
      }, () => backend.client);
    });
  });

  test('temperature_fit stays parsed on the refreshed options', () {
    final plan = DailyOutfitPlan.fromJson({
      ..._day([1], refresh: true, context: 'c'),
      'outfits': [
        {..._option(1), 'temperature_fit': 'near'},
      ],
    });
    expect(plan.single.temperatureFit, TemperatureFit.near);
  });
}
