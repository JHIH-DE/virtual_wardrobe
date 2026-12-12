import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import 'package:uwearis/data/outfit_group.dart';
import '../helpers/seeded_notifiers.dart';

class _FakeOutfitsNotifier extends OutfitsNotifier {
  _FakeOutfitsNotifier(this._initial);
  final List<Outfit> _initial;

  @override
  Future<List<OutfitGroup>> build() async =>
      _initial.map(singleVersionGroup).toList();

  void set(List<Outfit> outfits) =>
      state = AsyncData(outfits.map(singleVersionGroup).toList());
}

Outfit _outfit(int id) =>
    Outfit(id: id, groupId: id, imageUrl: 'https://example.com/$id.jpg');

Map<String, dynamic> _outfitJson(
  int id, {
  bool isFavorite = false,
  int? tripPlanId,
}) => {
  'outfit_id': id,
  'trip_plan_id': ?tripPlanId,
  'group_id': id,
  'group_type': 'general',
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'is_favorite': isFavorite,
};

/// A stand-in `/daily_outfits` backend: [plan] is today's picked outfit ids
/// (empty = no plan), and [onGenerate] decides each POST's outcome from its
/// `alternatives_per_day` — returning the ids to pick, or null for a 422
/// `INSUFFICIENT_OUTFIT_DATA`. A PATCH to `/outfit/{group}/{outfit}` sets
/// that outfit's [favorites] membership, or answers [patchStatus] if set.
class _Backend {
  _Backend({this.plan = const [], this.onGenerate});

  List<int> plan;
  List<int>? Function(int alternatives)? onGenerate;
  final generateAlternatives = <int>[];
  final favorites = <int>{};
  // Outfit id → the trip it was picked from.
  final tripOf = <int, int>{};
  int? patchStatus;
  var getCount = 0;

  Map<String, dynamic> _planJson(int id) => _outfitJson(
    id,
    isFavorite: favorites.contains(id),
    tripPlanId: tripOf[id],
  );

  MockClient get client => MockClient((request) async {
    if (request.method == 'PATCH') {
      if (patchStatus != null) {
        return jsonResponse({
          'success': false,
          'message': 'boom',
          'data': null,
          'error_code': null,
        }, status: patchStatus!);
      }
      final id = int.parse(request.url.pathSegments.last);
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      if (body['is_favorite'] == true) {
        favorites.add(id);
      } else {
        favorites.remove(id);
      }
      return jsonResponse(envelope(_planJson(id)));
    }
    if (request.method == 'POST') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final alternatives = body['alternatives_per_day'] as int;
      generateAlternatives.add(alternatives);
      final picked = onGenerate?.call(alternatives);
      if (picked == null) {
        return jsonResponse({
          'success': false,
          'message': 'Not enough outfits',
          'data': null,
          'error_code': 'INSUFFICIENT_OUTFIT_DATA',
        }, status: 422);
      }
      plan = picked;
      return jsonResponse(
        envelope({'id': 1, 'outfits': plan.map(_planJson).toList()}),
      );
    }
    getCount++;
    return jsonResponse(
      envelope(plan.isEmpty ? null : {'outfits': plan.map(_planJson).toList()}),
    );
  });
}

Future<void> _withDaily(
  _Backend backend,
  List<Outfit> outfits,
  Future<void> Function(ProviderContainer c, _FakeOutfitsNotifier o) body,
) {
  final fakeOutfits = _FakeOutfitsNotifier(outfits);
  return http.runWithClient(() async {
    final container = ProviderContainer(
      overrides: [
        outfitsProvider.overrideWith(() => fakeOutfits),
        tripDetailProvider.overrideWithBuild(
          (_, _) => const TripOutfitCollection(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(dailyOutfitProvider.future);
    await body(container, fakeOutfits);
  }, () => backend.client);
}

List<int> _ids(ProviderContainer c) =>
    c.read(dailyOutfitProvider).value!.map((o) => o.id).toList();

void main() {
  setUp(setUpFakeAuth);

  test('reads an existing plan without generating', () {
    final backend = _Backend(plan: [1, 2]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, _) async {
      expect(_ids(c), [1, 2]);
      expect(backend.generateAlternatives, isEmpty);
    });
  });

  test('generates a primary plus alternatives when today has no plan', () {
    final backend = _Backend(onGenerate: (_) => [3, 1, 2]);
    final outfits = [_outfit(1), _outfit(2), _outfit(3)];
    return _withDaily(backend, outfits, (c, _) async {
      expect(backend.generateAlternatives, [
        DailyOutfitNotifier.alternativesPerDay,
      ]);
      expect(_ids(c), [3, 1, 2]);
      // The generate response carries the outfits; no second GET.
      expect(backend.getCount, 1);
    });
  });

  test("settles for a primary alone when today's weather leaves too few "
      'outfits for alternatives', () {
    final backend = _Backend(onGenerate: (n) => n == 0 ? [2] : null);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, _) async {
      expect(backend.generateAlternatives, [2, 0]);
      expect(_ids(c), [2]);
    });
  });

  test('skips generating when the user has no outfits yet', () {
    final backend = _Backend(onGenerate: (_) => [1]);
    return _withDaily(backend, const [], (c, _) async {
      expect(_ids(c), isEmpty);
      expect(backend.generateAlternatives, isEmpty);
    });
  });

  test("doesn't retry an INSUFFICIENT_OUTFIT_DATA day until the user's "
      'outfits change', () {
    final backend = _Backend(onGenerate: (_) => null);
    return _withDaily(backend, [_outfit(1)], (c, outfits) async {
      expect(_ids(c), isEmpty);
      expect(backend.generateAlternatives, [2, 0]);

      await c.read(dailyOutfitProvider.notifier).refresh();
      expect(backend.generateAlternatives, [2, 0]);

      backend.onGenerate = (_) => [5];
      outfits.set([_outfit(1), _outfit(5)]);
      await pumpEventQueue();
      expect(backend.generateAlternatives, [2, 0, 2]);
      expect(_ids(c), [5]);
    });
  });

  test('a change to My Outfits re-reads today in place, without a loading '
      'state', () {
    final backend = _Backend(plan: [1, 2]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, outfits) async {
      final states = <AsyncValue<List<Outfit>>>[];
      c.listen(dailyOutfitProvider, (_, next) => states.add(next));

      // Deleting outfit 2 also drops it from today's plan server-side.
      backend.plan = [1];
      outfits.set([_outfit(1)]);
      await pumpEventQueue();

      expect(_ids(c), [1]);
      expect(states.any((s) => s.isLoading), isFalse);
    });
  });

  test('a My Outfits change arriving mid-sync gets its own re-read after '
      'that sync, rather than being dropped', () {
    final backend = _Backend(plan: [1, 2]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, outfits) async {
      final before = backend.getCount;
      outfits.set([_outfit(1)]); // outfit 2 (in today's plan) deleted
      // Lands while the first re-read is still in flight: outfit 1, also in
      // the plan, re-rendered (a new image cache key).
      backend.plan = [1];
      outfits.set([
        Outfit(
          id: 1,
          groupId: 1,
          imageUrl: 'https://example.com/1.jpg',
          resultImageCacheKey: 'rerendered',
        ),
      ]);
      await pumpEventQueue();

      expect(backend.getCount - before, 2);
      expect(_ids(c), [1]);
    });
  });

  // A full plan (three options of unknown or comfortable fit) can't be
  // improved by a new outfit, so it costs no re-read and no re-pick.
  test('a new outfit while today already has a full plan re-reads nothing', () {
    final backend = _Backend(plan: [1, 2, 3], onGenerate: (_) => [4]);
    final seed = [_outfit(1), _outfit(2), _outfit(3)];
    return _withDaily(backend, seed, (c, outfits) async {
      final before = backend.getCount;
      outfits.set([...seed, _outfit(4)]);
      await pumpEventQueue();

      expect(backend.getCount - before, 0);
      expect(backend.generateAlternatives, isEmpty);
      expect(_ids(c), [1, 2, 3]);
    });
  });

  test('a new outfit while today has fewer than three options re-picks '
      'once', () {
    final backend = _Backend(plan: [1, 2], onGenerate: (_) => [1, 2, 3]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, outfits) async {
      final before = backend.getCount;
      outfits.set([_outfit(1), _outfit(2), _outfit(3)]);
      await pumpEventQueue();

      expect(backend.getCount - before, 1);
      expect(backend.generateAlternatives, hasLength(1));
      expect(_ids(c), [1, 2, 3]);
    });
  });

  test('deleting an outfit outside a short plan neither re-reads nor '
      're-picks', () {
    final backend = _Backend(plan: [1], onGenerate: (_) => [2]);
    final seed = [_outfit(1), _outfit(2), _outfit(3)];
    return _withDaily(backend, seed, (c, outfits) async {
      final before = backend.getCount;
      outfits.set([_outfit(1), _outfit(2)]);
      await pumpEventQueue();

      expect(backend.getCount - before, 0);
      expect(backend.generateAlternatives, isEmpty);
      expect(_ids(c), [1]);
    });
  });

  test("a write to the trip of a trip outfit in today's plan re-reads "
      'today; another trip costs nothing', () {
    final backend = _Backend(plan: [1, 2])..tripOf[2] = 7;
    return _withDaily(backend, [_outfit(1)], (c, _) async {
      await c.read(tripDetailProvider(8).future);
      await c.read(tripDetailProvider(7).future);
      final before = backend.getCount;

      c
          .read(tripDetailProvider(8).notifier)
          .setCollection(const TripOutfitCollection());
      await pumpEventQueue();
      expect(backend.getCount - before, 0);

      // Outfit 2 removed from trip 7, which drops it from today's plan.
      backend.plan = [1];
      c
          .read(tripDetailProvider(7).notifier)
          .setCollection(const TripOutfitCollection());
      await pumpEventQueue();
      expect(backend.getCount - before, 1);
      expect(_ids(c), [1]);
    });
  });

  test('toggleOutfitFavorite flips the heart in both today and My Outfits', () {
    final backend = _Backend(plan: [1, 2]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, _) async {
      final target = c.read(dailyOutfitProvider).value![1];
      await c.read(dailyOutfitProvider.notifier).toggleOutfitFavorite(target);
      await pumpEventQueue();

      expect(backend.favorites, {2});
      expect(c.read(dailyOutfitProvider).value![1].isFavorite, isTrue);
      expect(
        outfitGroupCovers(
          c.read(outfitsProvider).value!,
        ).firstWhere((o) => o.id == 2).isFavorite,
        isTrue,
      );
    });
  });

  test('a second toggleOutfitFavorite on the same outfit while the first '
      'is in flight is ignored', () {
    final backend = _Backend(plan: [1, 2]);
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, _) async {
      final notifier = c.read(dailyOutfitProvider.notifier);
      final first = notifier.toggleOutfitFavorite(
        c.read(dailyOutfitProvider).value![1],
      );
      // What a second tap passes: the already-flipped outfit.
      final second = notifier.toggleOutfitFavorite(
        c.read(dailyOutfitProvider).value![1],
      );
      await Future.wait([first, second]);
      await pumpEventQueue();

      expect(backend.favorites, {2});
      expect(c.read(dailyOutfitProvider).value![1].isFavorite, isTrue);
    });
  });

  test('toggleOutfitFavorite rolls back and rethrows when the PATCH fails', () {
    final backend = _Backend(plan: [1, 2])..patchStatus = 400;
    return _withDaily(backend, [_outfit(1), _outfit(2)], (c, _) async {
      final target = c.read(dailyOutfitProvider).value![0];
      await expectLater(
        c.read(dailyOutfitProvider.notifier).toggleOutfitFavorite(target),
        throwsA(anything),
      );

      expect(c.read(dailyOutfitProvider).value![0].isFavorite, isFalse);
      expect(
        outfitGroupCovers(
          c.read(outfitsProvider).value!,
        ).firstWhere((o) => o.id == 1).isFavorite,
        isFalse,
      );
    });
  });

  test('updateOutfitTags rolls back and rethrows when the PATCH fails', () {
    final backend = _Backend(plan: [1])..patchStatus = 400;
    return _withDaily(backend, [_outfit(1)], (c, _) async {
      final target = c.read(dailyOutfitProvider).value!.single;
      await expectLater(
        c
            .read(dailyOutfitProvider.notifier)
            .updateOutfitTags(
              target,
              style: ['street'],
              temperature: (minC: 18, maxC: 27),
            ),
        throwsA(anything),
      );

      final shown = c.read(dailyOutfitProvider).value!.single;
      expect(shown.style, isEmpty);
      expect(shown.suitableTempMinC, isNull);
      expect(shown.suitableTempSource, OutfitTemperatureSource.auto);
      expect(
        outfitGroupCovers(c.read(outfitsProvider).value!).single.style,
        isEmpty,
      );
    });
  });
}
