import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/core/services/profile_service.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/data/temperature_fit.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import '../helpers/seeded_notifiers.dart';

// Outfit Temperature v2 (backend docs/requirements/outfit_temperature_v2.md):
// partial plans, near options, the 422 reasons, and what makes today's plan
// be re-judged.

Outfit _outfit(int id, {List<int> garmentIds = const []}) => Outfit(
  id: id,
  groupId: id,
  imageUrl: 'https://example.com/$id.jpg',
  garmentIds: garmentIds,
);

Map<String, dynamic> _optionJson(int id, {String? fit, String? hint}) => {
  'outfit_id': id,
  'group_id': id,
  'group_type': 'general',
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'garment_ids': [id * 10],
  'temperature_fit': ?fit,
  'temperature_hint': ?hint,
};

/// A v2 `/daily_outfits` backend. [plan] is what GET returns (null = no
/// plan); [onGenerate] answers each POST: a plan body, or a 422 `params`
/// map (`{}` for a 422 without params, like an older backend).
class _Backend {
  _Backend({this.plan, this.onGenerate});

  Map<String, dynamic>? plan;
  Object Function(Map<String, dynamic> body)? onGenerate;
  final generateBodies = <Map<String, dynamic>>[];
  var getCount = 0;

  /// Awaited before answering a generate, so a test can hold its reply.
  Future<void> Function()? beforeGenerate;
  final otherRequests = <String>[];

  MockClient get client => MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/daily_outfits/generate')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      generateBodies.add(body);
      final answer = onGenerate!(body);
      await beforeGenerate?.call();
      if (answer is _Refusal) {
        return jsonResponse({
          'success': false,
          'message': 'Not enough outfits',
          'data': null,
          'error_code': 'INSUFFICIENT_OUTFIT_DATA',
          'params': ?answer.params,
        }, status: 422);
      }
      plan = answer as Map<String, dynamic>;
      return jsonResponse(envelope({'id': 1, ...plan!}));
    }
    if (path.contains('/daily_outfits/')) {
      getCount++;
      return jsonResponse(envelope(plan));
    }
    otherRequests.add('${request.method} $path');
    if (path.contains('/garments/')) {
      return jsonResponse(
        envelope({
          'id': 10,
          'name': 'Coat',
          'category': 'outer',
          'sub_category': 'coat',
          'upload_url': '',
          'object_name': '',
        }),
      );
    }
    if (path.endsWith('/users/me')) {
      return jsonResponse(envelope({'name': 'A', 'temperature_offset_c': 2}));
    }
    // PATCH /outfit/{group}/{outfit}
    final id = int.parse(request.url.pathSegments.last);
    return jsonResponse(
      envelope({
        ..._optionJson(id),
        'suitable_temp_min_c': 5,
        'suitable_temp_max_c': 12,
        'suitable_temp_source': 'manual',
      }),
    );
  });
}

class _Refusal {
  const _Refusal(this.params);
  final Map<String, dynamic>? params;
}

Map<String, dynamic> _planOf(
  List<Map<String, dynamic>> options, {
  String? status,
  double? felt,
}) => {
  'temperature_status': ?status,
  'felt_temperature_c': ?felt,
  'outfits': options,
};

Future<void> _withDaily(
  _Backend backend,
  List<Outfit> outfits,
  Future<void> Function(ProviderContainer c) body,
) {
  return http.runWithClient(() async {
    final container = ProviderContainer(
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(outfits)),
        tripDetailProvider.overrideWithBuild(
          (_, _) => const TripOutfitCollection(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(dailyOutfitProvider, (_, _) {});
    await container.read(dailyOutfitProvider.future);
    await body(container);
  }, () => backend.client);
}

DailyOutfitPlan _plan(ProviderContainer c) =>
    c.read(dailyOutfitProvider).value!;

final _threeOutfits = [_outfit(1), _outfit(2), _outfit(3)];

class _SettableOutfits extends OutfitsNotifier {
  _SettableOutfits(this._initial);
  final List<Outfit> _initial;

  @override
  Future<List<OutfitGroup>> build() async =>
      _initial.map(singleVersionGroup).toList();

  void set(List<Outfit> outfits) =>
      state = AsyncData(outfits.map(singleVersionGroup).toList());
}

/// [_withDaily] with My Outfits a test can change.
Future<void> _withSettable(
  _Backend backend,
  List<Outfit> outfits,
  Future<void> Function(ProviderContainer c, _SettableOutfits outfits) body,
) {
  return http.runWithClient(() async {
    final notifier = _SettableOutfits(outfits);
    final container = ProviderContainer(
      overrides: [
        outfitsProvider.overrideWith(() => notifier),
        tripDetailProvider.overrideWithBuild(
          (_, _) => const TripOutfitCollection(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(dailyOutfitProvider, (_, _) {});
    await container.read(dailyOutfitProvider.future);
    await body(container, notifier);
  }, () => backend.client);
}

Map<String, dynamic> _comfortableOf(List<int> ids) => _planOf([
  for (final id in ids) _optionJson(id, fit: 'comfortable'),
], status: 'comfortable');

Map<String, dynamic> _nearOf(List<int> ids) => _planOf([
  for (final id in ids) _optionJson(id, fit: 'near', hint: 'may_feel_cold'),
], status: 'near');

void main() {
  setUp(setUpFakeAuth);

  group('generate with allow_partial', () {
    for (final count in [1, 2, 3]) {
      test('shows the $count option(s) it returns, unpadded', () {
        final backend = _Backend(
          onGenerate: (_) => _planOf([
            for (var i = 1; i <= count; i++) _optionJson(i),
          ], status: 'comfortable'),
        );
        return _withDaily(backend, _threeOutfits, (c) async {
          expect(backend.generateBodies, hasLength(1));
          expect(backend.generateBodies.single['allow_partial'], isTrue);
          expect(
            backend.generateBodies.single['alternatives_per_day'],
            DailyOutfitNotifier.alternativesPerDay,
          );
          expect(_plan(c), hasLength(count));
          expect(_plan(c).isOnlyNear, isFalse);
        });
      });
    }

    test('a near-only day keeps its status and each option its hint', () {
      final backend = _Backend(
        onGenerate: (_) => _planOf(
          [
            _optionJson(1, fit: 'near', hint: 'may_feel_cold'),
            _optionJson(2, fit: 'near', hint: 'may_feel_warm'),
          ],
          status: 'near',
          felt: 14,
        ),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        final plan = _plan(c);
        expect(plan.isOnlyNear, isTrue);
        expect(plan.feltTemperatureC, 14);
        expect(plan.first.temperatureHint, TemperatureHint.mayFeelCold);
        expect(plan.last.temperatureHint, TemperatureHint.mayFeelWarm);
      });
    });

    test('GET with an empty plan (its options no longer suit) generates', () {
      final backend = _Backend(
        plan: _planOf(const []),
        onGenerate: (_) => _planOf([_optionJson(2)]),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        expect(backend.getCount, 1);
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c).map((o) => o.id), [2]);
      });
    });

    test('GET with only outside options counts as no plan', () {
      final backend = _Backend(
        plan: _planOf([_optionJson(1, fit: 'outside')], status: 'outside'),
        onGenerate: (_) => _planOf([_optionJson(3)]),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c).map((o) => o.id), [3]);
      });
    });
  });

  group('422 INSUFFICIENT_OUTFIT_DATA', () {
    final cases = <String, (Map<String, dynamic>, DailyOutfitShortage)>{
      'temperature + warmer': (
        {
          'required': 3,
          'available': 0,
          'reason': 'temperature',
          'felt_temperature_c': 8.0,
          'need': 'warmer',
        },
        const DailyOutfitShortage(
          reason: DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.warmer,
          feltTemperatureC: 8,
        ),
      ),
      'temperature + lighter': (
        {
          'reason': 'temperature',
          'felt_temperature_c': 31.5,
          'need': 'lighter',
        },
        const DailyOutfitShortage(
          reason: DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.lighter,
          feltTemperatureC: 31.5,
        ),
      ),
      'temperature + null need, unknown temperature': (
        {'reason': 'temperature', 'need': null},
        const DailyOutfitShortage(
          reason: DailyOutfitShortageReason.temperature,
        ),
      ),
      'wardrobe': (
        {'required': 3, 'available': 0, 'reason': 'wardrobe'},
        const DailyOutfitShortage(reason: DailyOutfitShortageReason.wardrobe),
      ),
    };
    cases.forEach((name, testCase) {
      final (params, expected) = testCase;
      test('$name: an empty plan with that reason, one request only', () {
        final backend = _Backend(onGenerate: (_) => _Refusal(params));
        return _withDaily(backend, _threeOutfits, (c) async {
          final shortage = _plan(c).shortage!;
          expect(_plan(c), isEmpty);
          expect(shortage.reason, expected.reason);
          expect(shortage.need, expected.need);
          expect(shortage.feltTemperatureC, expected.feltTemperatureC);
          // A backend that says why: no primary-only second request.
          expect(backend.generateBodies, hasLength(1));
        });
      });
    });

    test('an unknown reason or need is no reason (the old handling)', () {
      expect(
        DailyOutfitShortage.fromParams({'reason': 'weather', 'need': 'x'}),
        isNull,
      );
      expect(
        DailyOutfitShortage.fromParams({
          'reason': 'temperature',
          'need': 'hotter',
        })!.need,
        isNull,
      );
      expect(DailyOutfitShortage.fromParams({'required': 3}), isNull);
    });

    test('without params (older backend): primary-only fallback, no '
        'shortage', () {
      final backend = _Backend(
        onGenerate: (body) => body['alternatives_per_day'] == 0
            ? _planOf([_optionJson(2)])
            : const _Refusal(null),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        expect(backend.generateBodies.map((b) => b['alternatives_per_day']), [
          2,
          0,
        ]);
        expect(_plan(c).map((o) => o.id), [2]);
        expect(_plan(c).shortage, isNull);
      });
    });

    test('refresh and rebuild-driven reads never generate again for the '
        'same day and outfits', () {
      final backend = _Backend(
        onGenerate: (_) => const _Refusal({'reason': 'wardrobe'}),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        final notifier = c.read(dailyOutfitProvider.notifier);
        for (var i = 0; i < 5; i++) {
          await notifier.refresh();
          await notifier.refreshIfNeeded();
        }
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(1));
        // Every read still answers with the reason.
        expect(_plan(c).shortage?.reason, DailyOutfitShortageReason.wardrobe);
        expect(backend.getCount, 11);
      });
    });

    test('concurrent refreshes share one pass', () {
      final backend = _Backend(
        onGenerate: (_) => _planOf([_optionJson(1)]),
        plan: null,
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        final notifier = c.read(dailyOutfitProvider.notifier);
        backend.getCount = 0;
        await Future.wait([
          notifier.refresh(),
          notifier.refresh(),
          notifier.refresh(),
        ]);
        // The first pass, plus one queued pass shared by the rest.
        expect(backend.getCount, 2);
        expect(backend.generateBodies, hasLength(1));
      });
    });
  });

  group('re-judging today', () {
    test("an edited garment in today's full plan re-reads it; one "
        "elsewhere doesn't, and nothing re-picks", () {
      final full = _planOf([
        _optionJson(1, fit: 'comfortable'),
        _optionJson(2, fit: 'comfortable'),
        _optionJson(3, fit: 'comfortable'),
      ], status: 'comfortable');
      final backend = _Backend(onGenerate: (_) => full);
      final outfits = [
        _outfit(1, garmentIds: [10]),
        _outfit(2, garmentIds: [20]),
        _outfit(3, garmentIds: [30]),
        _outfit(4, garmentIds: [40]),
      ];
      return _withDaily(backend, outfits, (c) async {
        final gets = backend.getCount;
        await GarmentService().updateGarment(_garment(10));
        await pumpEventQueue();
        expect(backend.getCount, gets + 1);

        // Outfit 4 isn't recommended and three comfortable options can't
        // be improved on.
        await GarmentService().updateGarment(_garment(40));
        await pumpEventQueue();
        await GarmentService().updateGarment(_garment(99));
        await pumpEventQueue();
        expect(backend.getCount, gets + 1);
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c).map((o) => o.id), [1, 2, 3]);
      });
    });

    test('an edit that leaves today near-only re-picks once; a re-pick that '
        'finds nothing better keeps the near plan', () {
      var picks = [_optionJson(1, fit: 'comfortable')];
      final backend = _Backend(
        onGenerate: (_) => _planOf(picks, status: 'comfortable'),
      );
      final outfits = [
        _outfit(1, garmentIds: [10]),
        _outfit(2, garmentIds: [20]),
      ];
      return _withDaily(backend, outfits, (c) async {
        // GET re-judges option 1 as near; the re-pick finds outfit 2.
        backend.plan = _planOf([
          _optionJson(1, fit: 'near', hint: 'may_feel_warm'),
        ], status: 'near');
        picks = [_optionJson(2, fit: 'comfortable')];
        await GarmentService().updateGarment(_garment(10));
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [2]);
        expect(_plan(c).isOnlyNear, isFalse);
      });
    });

    test('a re-pick refused (422) keeps the plan GET returned, with no '
        'shortage and no further generate', () {
      var refuse = false;
      final backend = _Backend(
        onGenerate: (_) => refuse
            ? const _Refusal({'reason': 'temperature', 'need': 'warmer'})
            : _planOf([
                _optionJson(1, fit: 'near', hint: 'may_feel_cold'),
              ], status: 'near'),
      );
      final outfits = [
        _outfit(1, garmentIds: [10]),
        _outfit(2, garmentIds: [20]),
      ];
      return _withDaily(backend, outfits, (c) async {
        expect(_plan(c).isOnlyNear, isTrue);
        refuse = true;
        // An unrecommended outfit's garment: a near-only day may improve.
        await GarmentService().updateGarment(_garment(20));
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [1]);
        expect(_plan(c).isOnlyNear, isTrue);
        expect(_plan(c).shortage, isNull);

        // The refusal doesn't loop: nothing else generates on its own.
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
      });
    });

    test('a saved outfit temperature lets a refused day generate once '
        'more', () {
      var refuse = true;
      final backend = _Backend(
        onGenerate: (_) => refuse
            ? const _Refusal({'reason': 'temperature', 'need': 'warmer'})
            : _planOf([_optionJson(2)]),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        expect(backend.generateBodies, hasLength(1));
        refuse = false;
        await OutfitService().updateOutfit(
          2,
          2,
          suitableTemperature: (minC: 5, maxC: 12),
        );
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [2]);
        expect(_plan(c).shortage, isNull);
      });
    });

    test('a favorite (no temperature) re-reads nothing', () {
      final backend = _Backend(onGenerate: (_) => _planOf([_optionJson(1)]));
      return _withDaily(backend, _threeOutfits, (c) async {
        final gets = backend.getCount;
        await OutfitService().updateOutfit(1, 1, isFavorite: true);
        await pumpEventQueue();
        expect(backend.getCount, gets);
      });
    });

    test('a saved temperature offset re-reads today', () {
      final backend = _Backend(
        onGenerate: (_) => const _Refusal({'reason': 'temperature'}),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        backend.onGenerate = (_) => _planOf([_optionJson(3)]);
        await ProfileService().updateMyProfile(temperatureOffsetC: 2);
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [3]);
      });
    });

    test('updateOutfit keeps the option fit a copy from elsewhere lacks', () {
      final backend = _Backend(
        onGenerate: (_) => _planOf([
          _optionJson(1, fit: 'near', hint: 'may_feel_cold'),
        ], status: 'near'),
      );
      return _withDaily(backend, _threeOutfits, (c) async {
        c
            .read(dailyOutfitProvider.notifier)
            .updateOutfit(_outfit(1).copyWith(isFavorite: true));
        final option = _plan(c).single;
        expect(option.isFavorite, isTrue);
        expect(option.temperatureHint, TemperatureHint.mayFeelCold);
        expect(_plan(c).isOnlyNear, isTrue);
      });
    });
  });

  group('candidate mutations', () {
    test('a new outfit on a near-only day re-reads, then re-picks once', () {
      final backend = _Backend(onGenerate: (_) => _nearOf([1]));
      return _withSettable(backend, [_outfit(1)], (c, outfits) async {
        expect(_plan(c).isOnlyNear, isTrue);
        final gets = backend.getCount;
        backend.onGenerate = (_) => _comfortableOf([2]);

        outfits.set([_outfit(1), _outfit(2)]);
        await pumpEventQueue();
        expect(backend.getCount, gets + 1);
        expect(backend.generateBodies, hasLength(2));
        expect(backend.generateBodies.last['allow_partial'], isTrue);
        expect(_plan(c).map((o) => o.id), [2]);
        expect(_plan(c).temperatureStatus, TemperatureFit.comfortable);
      });
    });

    test('a new outfit beside three comfortable options changes nothing', () {
      final backend = _Backend(onGenerate: (_) => _comfortableOf([1, 2, 3]));
      return _withSettable(backend, _threeOutfits, (c, outfits) async {
        final gets = backend.getCount;
        outfits.set([..._threeOutfits, _outfit(4)]);
        await pumpEventQueue();
        expect(backend.getCount, gets);
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c).map((o) => o.id), [1, 2, 3]);
      });
    });

    test('a new outfit after a refused day generates again', () {
      final backend = _Backend(
        onGenerate: (_) => const _Refusal({'reason': 'temperature'}),
      );
      return _withSettable(backend, [_outfit(1)], (c, outfits) async {
        expect(_plan(c).shortage, isNotNull);
        backend.onGenerate = (_) => _comfortableOf([2]);
        outfits.set([_outfit(1), _outfit(2)]);
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [2]);
        expect(_plan(c).shortage, isNull);
      });
    });

    test("deleting one of today's options re-reads; a full plan GET "
        "returns isn't re-picked", () {
      final backend = _Backend(onGenerate: (_) => _comfortableOf([1, 2, 3]));
      final four = [..._threeOutfits, _outfit(4)];
      return _withSettable(backend, four, (c, outfits) async {
        final gets = backend.getCount;
        // The backend replaces the deleted option on its next read.
        backend.plan = _comfortableOf([1, 2, 4]);
        outfits.set([_outfit(1), _outfit(2), _outfit(4)]);
        await pumpEventQueue();
        expect(backend.getCount, gets + 1);
        expect(backend.generateBodies, hasLength(1));
        expect(_plan(c).map((o) => o.id), [1, 2, 4]);
      });
    });

    test("deleting one of today's options re-picks a plan left short", () {
      final backend = _Backend(onGenerate: (_) => _comfortableOf([1, 2]));
      return _withSettable(backend, _threeOutfits, (c, outfits) async {
        backend.plan = _comfortableOf([1]); // GET: option 2 dropped
        backend.onGenerate = (_) => _comfortableOf([1, 3]);
        outfits.set([_outfit(1), _outfit(3)]);
        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [1, 3]);
      });
    });

    test("an unrecommended outfit's temperature re-picks a near-only day "
        'but not a full comfortable one', () async {
      final near = _Backend(onGenerate: (_) => _nearOf([1]));
      await _withSettable(near, _threeOutfits, (c, _) async {
        near.onGenerate = (_) => _comfortableOf([2]);
        await OutfitService().updateOutfit(
          2,
          2,
          suitableTemperature: (minC: 5, maxC: 12),
        );
        await pumpEventQueue();
        expect(near.generateBodies, hasLength(2));
        expect(_plan(c).map((o) => o.id), [2]);
      });

      final full = _Backend(onGenerate: (_) => _comfortableOf([1, 2, 3]));
      final four = [..._threeOutfits, _outfit(4)];
      await _withSettable(full, four, (c, _) async {
        final gets = full.getCount;
        await OutfitService().updateOutfit(
          4,
          4,
          suitableTemperature: (minC: 5, maxC: 12),
        );
        await pumpEventQueue();
        expect(full.getCount, gets);
        expect(full.generateBodies, hasLength(1));
      });
    });

    test('a burst of changes on a near-only day re-picks at most twice, '
        'never in a loop', () {
      final backend = _Backend(onGenerate: (_) => _nearOf([1]));
      return _withSettable(backend, [_outfit(1)], (c, outfits) async {
        // Every re-pick still finds only near options.
        outfits.set([_outfit(1), _outfit(2)]);
        outfits.set([_outfit(1), _outfit(2), _outfit(3)]);
        outfits.set([_outfit(1), _outfit(2), _outfit(3), _outfit(4)]);
        await pumpEventQueue();
        final generates = backend.generateBodies.length;
        expect(generates, inInclusiveRange(2, 3));

        await pumpEventQueue();
        expect(backend.generateBodies, hasLength(generates));
        expect(_plan(c).isOnlyNear, isTrue);
      });
    });

    test("a re-pick landing after a sign-in doesn't reach the next "
        'account', () {
      final backend = _Backend(onGenerate: (_) => _nearOf([1]));
      return _withSettable(backend, [_outfit(1)], (c, outfits) async {
        final generateSent = Completer<void>();
        final release = Completer<void>();
        backend
          ..onGenerate = ((_) => _comfortableOf([2]))
          ..beforeGenerate = () {
            backend.beforeGenerate = null;
            generateSent.complete();
            return release.future;
          };
        outfits.set([_outfit(1), _outfit(2)]);
        await generateSent.future;

        // The next account signs in; its own plan is a single option 3.
        backend
          ..plan = _comfortableOf([3])
          ..onGenerate = ((_) => _comfortableOf([3]));
        c.invalidate(dailyOutfitProvider);
        await c.read(dailyOutfitProvider.future);
        expect(_plan(c).map((o) => o.id), [3]);

        // The old account's re-pick answers only now.
        release.complete();
        await pumpEventQueue();
        expect(_plan(c).map((o) => o.id), [3]);
      });
    });
  });

  group('session isolation', () {
    test("a reply landing after a sign-in doesn't reach the next account, "
        'and its refusal is forgotten', () {
      final backend = _Backend(
        onGenerate: (_) => const _Refusal({'reason': 'wardrobe'}),
      );
      final generateSent = Completer<void>();
      final release = Completer<void>();
      backend.beforeGenerate = () {
        backend.beforeGenerate = null;
        generateSent.complete();
        return release.future;
      };
      return http.runWithClient(() async {
        final container = ProviderContainer(
          overrides: [
            outfitsProvider.overrideWith(
              () => SeededOutfitsNotifier(_threeOutfits),
            ),
            tripDetailProvider.overrideWithBuild(
              (_, _) => const TripOutfitCollection(),
            ),
          ],
        );
        addTearDown(container.dispose);
        container.listen(dailyOutfitProvider, (_, _) {});
        await generateSent.future;
        // The next account signs in while the first one's generate is out.
        container.invalidate(dailyOutfitProvider);
        backend.onGenerate = (_) => _planOf([_optionJson(1)]);
        release.complete();
        await container.read(dailyOutfitProvider.future);
        await pumpEventQueue();
        final plan = container.read(dailyOutfitProvider).value!;
        expect(plan.map((o) => o.id), [1]);
        expect(plan.shortage, isNull);
      }, () => backend.client);
    });
  });
}

Garment _garment(int id) => Garment(
  id: id,
  name: 'Coat',
  category: GarmentCategory.outer,
  subCategory: 'coat',
  uploadUrl: '',
  objectName: '',
);
