import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/wardrobe_insights_provider.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/wardrobe_insights.dart';

import '../data/wardrobe_insights_test.dart' show insightsJson;
import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

const _garment = Garment(
  id: 5,
  name: 'Shirt',
  category: GarmentCategory.top,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  color: 'Black',
);

/// `/garments/insights` plus just enough of the garment and outfit
/// endpoints for their mutations to succeed. Each insights reply reports
/// [total] as it was when the request arrived.
class _Backend {
  int total = 1;
  int insightsCalls = 0;

  /// The next insights reply waits on its completer (one per request, in
  /// order of arrival).
  final List<Completer<void>> holds = [];

  /// A status code for the next insights reply instead of 200 (one-shot).
  int? failNext;

  late final MockClient client = MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'GET' && path.endsWith('/garments/insights')) {
      insightsCalls++;
      final snapshot = total;
      final fail = failNext;
      failNext = null;
      if (holds.isNotEmpty) await holds.removeAt(0).future;
      if (fail != null) {
        return jsonResponse({
          'success': false,
          'error_code': 'X',
          'message': 'x',
        }, status: fail);
      }
      return jsonResponse(envelope(insightsJson(total: snapshot)));
    }
    final garmentJson = {
      'id': 5,
      'name': 'Shirt',
      'category': 'Top',
      'color': 'Black',
    };
    final outfitJson = {
      'outfit_id': 70,
      'group_id': 40,
      'group_type': 'general',
      'status': 'completed',
      'garment_ids': [5, 6],
      'result_image_url': 'https://example.com/70.jpg',
    };
    if (path.contains('/garments')) {
      if (request.method == 'DELETE') return jsonResponse(envelope(null));
      return jsonResponse(envelope(garmentJson));
    }
    if (path.contains('/outfit')) {
      if (request.method == 'DELETE') return jsonResponse(envelope(null));
      if (path.endsWith('/move')) {
        return jsonResponse(
          envelope({
            'group_id': 41,
            'type': 'general',
            'outfits': [outfitJson],
          }),
        );
      }
      if (path.contains('/generations/')) {
        return jsonResponse(
          envelope({'status': 'succeeded', 'outfit': outfitJson}),
        );
      }
      return jsonResponse(envelope(outfitJson));
    }
    return jsonResponse(envelope({}));
  });
}

/// Lets a change notification, the reload it starts and its reply land.
Future<void> _settle() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUp(setUpFakeAuth);

  late _Backend backend;
  late ProviderContainer container;

  setUp(() {
    backend = _Backend();
    container = ProviderContainer(retry: (_, _) => null);
    addTearDown(container.dispose);
  });

  Future<T> withBackend<T>(Future<T> Function() body) =>
      http.runWithClient(body, () => backend.client);

  /// Keeps the provider alive (it's auto-disposed) and returns its first
  /// value.
  Future<WardrobeInsights> watchInsights() async {
    container.listen(wardrobeInsightsProvider, (_, _) {});
    return container.read(wardrobeInsightsProvider.future);
  }

  int total() =>
      container.read(wardrobeInsightsProvider).value!.summary.totalGarments;

  test('first load reads the insights once', () {
    return withBackend(() async {
      final first = await watchInsights();
      expect(first.summary.totalGarments, 1);
      expect(backend.insightsCalls, 1);
    });
  });

  test('refresh keeps the counts on screen while it runs, then shows the '
      'new ones', () {
    return withBackend(() async {
      await watchInsights();
      backend.total = 2;
      final hold = Completer<void>();
      backend.holds.add(hold);
      final refreshing = container
          .read(wardrobeInsightsProvider.notifier)
          .refresh();
      await _settle();
      final during = container.read(wardrobeInsightsProvider);
      expect(during.isLoading, isFalse, reason: 'no loading flash');
      expect(during.value!.summary.totalGarments, 1);
      hold.complete();
      await refreshing;
      expect(total(), 2);
    });
  });

  test('a failed refresh keeps the counts and reports the error to the '
      'caller', () {
    return withBackend(() async {
      await watchInsights();
      backend.failNext = 500;
      await expectLater(
        container.read(wardrobeInsightsProvider.notifier).refresh(),
        throwsA(anything),
      );
      final state = container.read(wardrobeInsightsProvider);
      expect(state.hasError, isFalse);
      expect(state.value!.summary.totalGarments, 1);
    });
  });

  test('a failed first load is an error; invalidate retries it', () {
    return withBackend(() async {
      backend.failNext = 404;
      container.listen(wardrobeInsightsProvider, (_, _) {});
      await expectLater(
        container.read(wardrobeInsightsProvider.future),
        throwsA(anything),
      );
      expect(container.read(wardrobeInsightsProvider).hasError, isTrue);
      container.invalidate(wardrobeInsightsProvider);
      expect(
        (await container.read(
          wardrobeInsightsProvider.future,
        )).summary.totalGarments,
        1,
      );
    });
  });

  group('re-reads after a change', () {
    final mutations = <String, Future<void> Function()>{
      'a garment added': () => GarmentService().completeUpload(_garment, null),
      'a garment edited (colour, category, ownership)': () =>
          GarmentService().updateGarment(_garment),
      'a garment hidden': () => GarmentService().setHidden(5, isHidden: true),
      'a garment shown again': () =>
          GarmentService().setHidden(5, isHidden: false),
      'a garment deleted': () => GarmentService().deleteGarment(5),
      'a garment restored': () => GarmentService().restoreGarment(5),
      'a try-on outfit (or Add Version) completed': () =>
          OutfitService().generateOutfit(garmentIds: [5, 6], groupId: 40),
      'a Manual outfit created': () =>
          OutfitService().createManualOutfit(garmentIds: [5, 6], groupId: 40),
      'a lost try-on reply recovered by key (render landed)': () =>
          OutfitService().getGeneration('key-1'),
      'an outfit version deleted': () => OutfitService().deleteOutfit(40, 70),
      'an outfit group deleted': () => OutfitService().deleteGroup(40),
      'a version moved to another outfit': () =>
          OutfitService().moveOutfits(41, outfitIds: [70]),
    };
    for (final entry in mutations.entries) {
      test(entry.key, () {
        return withBackend(() async {
          await watchInsights();
          backend.total = 2;
          await entry.value();
          await _settle();
          expect(backend.insightsCalls, 2);
          expect(total(), 2);
        });
      });
    }
  });

  test('adding a garment announces garmentAdditions only — the edit '
      'stream (and its outfit/pin re-reads) stays quiet', () {
    return withBackend(() async {
      final added = <int>[];
      final changed = <int>[];
      final a = GarmentService.garmentAdditions.listen(added.add);
      final c = GarmentService.garmentChanges.listen(changed.add);
      addTearDown(a.cancel);
      addTearDown(c.cancel);
      await GarmentService().completeUpload(_garment, null);
      await _settle();
      expect(added, [5]);
      expect(changed, isEmpty);
    });
  });

  test('a re-render in place (same garments) does not re-read', () {
    return withBackend(() async {
      await watchInsights();
      await OutfitService().regenerateOutfit(40, 70);
      await _settle();
      expect(backend.insightsCalls, 1);
    });
  });

  test('a burst of changes costs one more read after the one in flight, '
      'and ends on the newest counts', () {
    return withBackend(() async {
      await watchInsights();
      final first = Completer<void>();
      backend.holds.add(first);
      backend.total = 2;
      await GarmentService().updateGarment(_garment);
      await _settle();
      expect(backend.insightsCalls, 2, reason: 'one reload in flight');

      backend.total = 3;
      for (var i = 0; i < 5; i++) {
        await GarmentService().setHidden(5, isHidden: i.isEven);
      }
      await _settle();
      expect(backend.insightsCalls, 2, reason: 'queued behind it');

      first.complete();
      await _settle();
      expect(backend.insightsCalls, 3);
      expect(total(), 3);
    });
  });

  test('an older reply never overwrites a newer one', () {
    return withBackend(() async {
      await watchInsights();
      final slow = Completer<void>();
      backend.holds.add(slow);
      backend.total = 2;
      final notifier = container.read(wardrobeInsightsProvider.notifier);
      final refreshing = notifier.refresh();
      await _settle();
      backend.total = 3;
      final again = notifier.refresh();
      await _settle();
      slow.complete();
      await Future.wait([refreshing, again]);
      await _settle();
      expect(total(), 3);
      expect(backend.insightsCalls, 3);
    });
  });

  test('a change during the first load re-reads after it, so the first '
      'reply cannot land last', () {
    return withBackend(() async {
      final firstLoad = Completer<void>();
      backend.holds.add(firstLoad);
      container.listen(wardrobeInsightsProvider, (_, _) {});
      await _settle();
      backend.total = 2;
      await GarmentService().updateGarment(_garment);
      await _settle();
      expect(backend.insightsCalls, 1, reason: 'waits for the first load');
      firstLoad.complete();
      await _settle();
      expect(backend.insightsCalls, 2);
      expect(total(), 2);
    });
  });

  test('a failed background re-read keeps the counts and marks them stale; '
      'refreshIfStale reads again, and does nothing when fresh', () {
    return withBackend(() async {
      await watchInsights();
      final notifier = container.read(wardrobeInsightsProvider.notifier);
      notifier.refreshIfStale();
      await _settle();
      expect(backend.insightsCalls, 1, reason: 'nothing stale yet');

      backend.failNext = 503;
      backend.total = 2;
      await GarmentService().updateGarment(_garment);
      await _settle();
      expect(backend.insightsCalls, 2);
      expect(container.read(wardrobeInsightsProvider).hasError, isFalse);
      expect(total(), 1);

      notifier.refreshIfStale();
      await _settle();
      expect(backend.insightsCalls, 3);
      expect(total(), 2);
    });
  });

  test('closed (no listener): changes cost no request', () {
    return withBackend(() async {
      final sub = container.listen(wardrobeInsightsProvider, (_, _) {});
      await container.read(wardrobeInsightsProvider.future);
      sub.close();
      await _settle();
      await GarmentService().updateGarment(_garment);
      await OutfitService().deleteGroup(40);
      await _settle();
      expect(backend.insightsCalls, 1);
    });
  });

  test('a reply landing after the page closed is dropped', () {
    return withBackend(() async {
      final sub = container.listen(wardrobeInsightsProvider, (_, _) {});
      await container.read(wardrobeInsightsProvider.future);
      final hold = Completer<void>();
      backend.holds.add(hold);
      backend.total = 2;
      unawaited(
        container
            .read(wardrobeInsightsProvider.notifier)
            .refresh()
            .catchError((_) {}),
      );
      await _settle();
      sub.close();
      await _settle();
      hold.complete();
      await _settle();
      container.listen(wardrobeInsightsProvider, (_, _) {});
      expect(
        (await container.read(
          wardrobeInsightsProvider.future,
        )).summary.totalGarments,
        2,
        reason: 'a fresh read, not the dropped reply or the old counts',
      );
    });
  });

  test('a sign-in (invalidate) never shows the previous account: a reload '
      'from the old session lands nowhere', () {
    return withBackend(() async {
      await watchInsights();
      final hold = Completer<void>();
      backend.holds.add(hold);
      unawaited(
        container
            .read(wardrobeInsightsProvider.notifier)
            .refresh()
            .catchError((_) {}),
      );
      await _settle();

      // invalidateSignedInProviders(), as at the next sign-in.
      backend.total = 7;
      container.invalidate(wardrobeInsightsProvider);
      expect(
        container.read(wardrobeInsightsProvider).isLoading,
        isTrue,
        reason:
            'the page shows nothing of a loading state, so the old '
            "account's counts it still carries are never on screen",
      );
      final fresh = await container.read(wardrobeInsightsProvider.future);
      expect(fresh.summary.totalGarments, 7);

      backend.total = 1;
      hold.complete();
      await _settle();
      expect(total(), 7, reason: "the old build's reply is dropped");
    });
  });

  test('a reload whose session ended writes nothing', () {
    return withBackend(() async {
      await watchInsights();
      final hold = Completer<void>();
      backend.holds.add(hold);
      backend.total = 2;
      final refreshing = container
          .read(wardrobeInsightsProvider.notifier)
          .refresh();
      await _settle();
      await AuthStorage.clear();
      hold.complete();
      await refreshing;
      final state = container.read(wardrobeInsightsProvider);
      expect(state.hasError, isFalse);
      expect(state.value!.summary.totalGarments, 1);
    });
  });

  test('auth expiry during a reload surfaces as a settled '
      'AuthExpiredException for the page listener', () {
    return withBackend(() async {
      await watchInsights();
      // A 401 whose token refresh gets no usable pair back (the fake
      // backend answers /auth/refresh with an empty body) is unrecoverable.
      backend.failNext = 401;
      await container
          .read(wardrobeInsightsProvider.notifier)
          .refresh()
          .catchError((_) {});
      final state = container.read(wardrobeInsightsProvider);
      expect(isSettledAuthExpiry(state), isTrue);
    });
  });
}
