import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/unstyled_garments_provider.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/data/garment.dart';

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

Map<String, dynamic> _row(int id, String category) => {
  'id': id,
  'name': 'G$id',
  'category': category,
  'sub_category': null,
  'style': null,
  'color': 'Black',
  'color_key': 'black',
  'color_family': 'black',
  'image_url': 'https://example.com/$id.jpg',
  'image_cache_key': 'k$id',
  'created_at': '2026-12-01T10:00:00+08:00',
};

/// The unstyled list as the backend would page it (oldest first), plus
/// just enough of the garment and outfit endpoints for mutations.
class _Backend {
  /// The unstyled garments, oldest first: (id, category).
  List<(int, String)> rows;

  /// Ids served without a usable id (a malformed row).
  final malformed = <int>{};

  final requests = <({String? category, int page, int size})>[];

  /// The next unstyled replies wait on these, in order of arrival.
  final List<Completer<void>> holds = [];
  int? failNext;

  _Backend(this.rows);

  int get calls => requests.length;

  late final MockClient client = MockClient((request) async {
    final path = request.url.path;
    if (request.method == 'GET' && path.endsWith('/insights/unstyled')) {
      final q = request.url.queryParameters;
      final category = q['category'];
      final page = int.parse(q['page']!);
      final size = int.parse(q['size']!);
      requests.add((category: category, page: page, size: size));
      final matching = [
        for (final r in rows)
          if (category == null || r.$2 == category) r,
      ];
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
      final start = (page - 1) * size;
      return jsonResponse(
        envelope({
          'items': [
            for (final r in matching.skip(start).take(size))
              malformed.contains(r.$1)
                  ? {..._row(r.$1, r.$2), 'id': null}
                  : _row(r.$1, r.$2),
          ],
          'total': matching.length,
          'page': page,
          'size': size,
        }),
      );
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
      return jsonResponse(envelope(outfitJson));
    }
    return jsonResponse(envelope({}));
  });
}

List<(int, String)> _tops(int count, {int from = 1}) => [
  for (var i = 0; i < count; i++) (from + i, 'Top'),
];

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
    backend = _Backend(_tops(45));
    container = ProviderContainer(retry: (_, _) => null);
    addTearDown(container.dispose);
  });

  Future<T> withBackend<T>(Future<T> Function() body) =>
      http.runWithClient(body, () => backend.client);

  ProviderSubscription<AsyncValue<UnstyledGarments>> watch([
    GarmentCategory? category,
  ]) => container.listen(unstyledGarmentsProvider(category), (_, _) {});

  Future<UnstyledGarments> first([GarmentCategory? category]) {
    watch(category);
    return container.read(unstyledGarmentsProvider(category).future);
  }

  UnstyledGarments current([GarmentCategory? category]) =>
      container.read(unstyledGarmentsProvider(category)).value!;

  UnstyledGarmentsNotifier notifier([GarmentCategory? category]) =>
      container.read(unstyledGarmentsProvider(category).notifier);

  List<int> ids([GarmentCategory? category]) => [
    for (final g in current(category).items) g.id,
  ];

  group('pagination', () {
    test('first load: page 1 of 20, All sends no category, total is the '
        "backend's", () {
      return withBackend(() async {
        final list = await first();
        expect(backend.requests, [(category: null, page: 1, size: 20)]);
        expect(list.items, hasLength(20));
        expect(list.total, 45);
        expect(list.hasMore, isTrue);
      });
    });

    test('a category is filtered by the backend', () {
      backend.rows = [..._tops(3), (100, 'Bottom'), (101, 'Bottom')];
      return withBackend(() async {
        final list = await first(GarmentCategory.bottom);
        expect(backend.requests.single.category, 'Bottom');
        expect([for (final g in list.items) g.id], [100, 101]);
        expect(list.total, 2);
        expect(list.hasMore, isFalse);
      });
    });

    test('loadMore appends the next page in order until the total, then '
        'asks for nothing', () {
      return withBackend(() async {
        await first();
        await notifier().loadMore();
        await notifier().loadMore();
        expect(ids(), [for (var i = 1; i <= 45; i++) i]);
        expect(current().hasMore, isFalse);
        await notifier().loadMore();
        expect(backend.requests.map((r) => (r.page, r.size)), [
          (1, 20),
          (2, 20),
          (3, 20),
        ]);
      });
    });

    test('repeated loadMore while one is in flight sends one request', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        final a = notifier().loadMore();
        final b = notifier().loadMore();
        final c = notifier().loadMore();
        await _settle();
        expect(current().loadingMore, isTrue);
        hold.complete();
        await Future.wait([a, b, c]);
        expect(backend.calls, 2);
        expect(ids(), hasLength(40));
      });
    });

    test('an id already on the list is not added twice (a shifted page)', () {
      return withBackend(() async {
        await first();
        // Garment 1 got styled elsewhere and nothing told us: page 2 now
        // starts at 22, and a garment added before 21 shifts it back.
        backend.rows = [(1, 'Top'), (2, 'Top'), ..._tops(43, from: 3)];
        backend.rows.insert(5, (999, 'Top'));
        await notifier().loadMore();
        final all = ids();
        expect(all.toSet(), hasLength(all.length));
      });
    });

    test('a failed next page keeps the loaded items, is not retried on its '
        'own, and Retry loads it', () {
      return withBackend(() async {
        await first();
        backend.failNext = 404;
        await notifier().loadMore();
        expect(ids(), hasLength(20));
        expect(current().loadMoreError, isNotNull);
        expect(current().loadingMore, isFalse);
        expect(
          container.read(unstyledGarmentsProvider(null)).hasError,
          isFalse,
        );

        await notifier().loadMore();
        expect(backend.calls, 2, reason: 'prefetch never retries a failure');

        await notifier().loadMore(retry: true);
        expect(backend.calls, 3);
        expect(ids(), hasLength(40));
        expect(current().loadMoreError, isNull);
      });
    });
  });

  group('reloads', () {
    final mutations = <String, Future<void> Function()>{
      'a garment added': () => GarmentService().completeUpload(_garment, null),
      'a garment edited': () => GarmentService().updateGarment(_garment),
      'a garment hidden': () => GarmentService().setHidden(5, isHidden: true),
      'a garment deleted': () => GarmentService().deleteGarment(5),
      'a Manual outfit created': () =>
          OutfitService().createManualOutfit(garmentIds: [5, 6], groupId: 40),
      'an outfit group deleted': () => OutfitService().deleteGroup(40),
      'a garment image replaced (flat-lay)': () async =>
          GarmentService.announceGarmentImageChange(5),
    };
    for (final entry in mutations.entries) {
      test('${entry.key} re-reads what is loaded', () {
        return withBackend(() async {
          await first();
          backend.rows = _tops(44, from: 2);
          await entry.value();
          await _settle();
          expect(backend.calls, 2);
          expect(ids().first, 2);
          expect(current().total, 44);
        });
      });
    }

    test('a reload re-reads every loaded page in one request, so offsets '
        'stay consistent', () {
      return withBackend(() async {
        await first();
        await notifier().loadMore();
        backend.rows = _tops(44, from: 2);
        await notifier().refresh();
        expect(backend.requests.last, (category: null, page: 1, size: 40));
        expect(ids(), [for (var i = 2; i <= 41; i++) i]);
        expect(current().loadedPages, 2);
        await notifier().loadMore();
        expect(backend.requests.last, (category: null, page: 3, size: 20));
        expect(ids(), [for (var i = 2; i <= 45; i++) i]);
      });
    });

    test('a reload is bounded: past 5 pages it keeps the first 100', () {
      backend.rows = _tops(150);
      return withBackend(() async {
        await first();
        for (var i = 0; i < 6; i++) {
          await notifier().loadMore();
        }
        expect(ids(), hasLength(140));
        await notifier().refresh();
        expect(backend.requests.last, (category: null, page: 1, size: 100));
        expect(ids(), hasLength(100));
        expect(current().loadedPages, 5);
        expect(current().hasMore, isTrue);
      });
    });

    test('past 100: a reload keeps the first 100, the next page reads at '
        'offset 100 with size 20, and nothing is skipped or doubled', () {
      backend.rows = _tops(150);
      return withBackend(() async {
        await first();
        for (var i = 0; i < 6; i++) {
          await notifier().loadMore();
        }
        expect(ids(), hasLength(140));
        // Garment 1 styled: the backend's list shifts by one.
        backend.rows = _tops(149, from: 2);
        await GarmentService().updateGarment(_garment);
        await _settle();
        expect(backend.requests.last, (category: null, page: 1, size: 100));
        expect(ids(), [for (var i = 2; i <= 101; i++) i]);
        expect(current().total, 149);
        for (var i = 0; i < 3; i++) {
          await notifier().loadMore();
        }
        expect(
          backend.requests
              .skip(backend.requests.length - 3)
              .map((r) => (r.page, r.size)),
          [(6, 20), (7, 20), (8, 20)],
        );
        expect(ids(), [for (var i = 2; i <= 150; i++) i]);
        expect(current().hasMore, isFalse);
      });
    });

    test('rows without an id are dropped but never end paging early', () {
      backend.malformed.addAll({for (var i = 21; i <= 40; i++) i});
      return withBackend(() async {
        await first();
        await notifier().loadMore();
        expect(ids(), hasLength(20), reason: 'page 2 was all malformed');
        expect(current().hasMore, isTrue, reason: 'paging counts pages');
        await notifier().loadMore();
        expect(ids(), [
          for (var i = 1; i <= 45; i++)
            if (i < 21 || i > 40) i,
        ]);
        expect(backend.calls, 3, reason: 'each page read once, no retries');
      });
    });

    test('a change during paging drops the page in flight; the reload '
        'wins', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        final loading = notifier().loadMore();
        await _settle();
        backend.rows = _tops(44, from: 2);
        await GarmentService().updateGarment(_garment);
        await _settle();
        hold.complete();
        await loading;
        await _settle();
        expect(ids(), [for (var i = 2; i <= 21; i++) i]);
        expect(current().loadingMore, isFalse);
        expect(current().total, 44);
      });
    });

    test('loadMore waits out a reload in flight', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        final refreshing = notifier().refresh();
        await _settle();
        await notifier().loadMore();
        expect(backend.calls, 2, reason: 'no page read during a reload');
        hold.complete();
        await refreshing;
      });
    });

    test('a burst of changes (and a refresh racing them) costs one more '
        'read after the one in flight', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        final refreshing = notifier().refresh();
        await _settle();
        for (var i = 0; i < 5; i++) {
          await GarmentService().updateGarment(_garment);
        }
        backend.rows = _tops(10);
        hold.complete();
        await refreshing;
        await _settle();
        expect(backend.calls, 3);
        expect(current().total, 10, reason: 'the last change is not missed');
      });
    });

    test('a failed reload keeps the list and is retried on refreshIfStale', () {
      return withBackend(() async {
        await first();
        backend.failNext = 404;
        await GarmentService().updateGarment(_garment);
        await _settle();
        expect(ids(), hasLength(20));
        expect(
          container.read(unstyledGarmentsProvider(null)).hasError,
          isFalse,
        );
        notifier().refreshIfStale();
        await _settle();
        expect(backend.calls, 3);
        notifier().refreshIfStale();
        await _settle();
        expect(backend.calls, 3, reason: 'no longer stale');
      });
    });

    test('a failed refresh reports its error to the caller', () {
      return withBackend(() async {
        await first();
        backend.failNext = 404;
        await expectLater(notifier().refresh(), throwsA(anything));
        expect(ids(), hasLength(20));
      });
    });
  });

  group('isolation', () {
    test("categories are separate lists: A's late reply never reaches B", () {
      backend.rows = [..._tops(3), (100, 'Bottom')];
      return withBackend(() async {
        final hold = Completer<void>();
        backend.holds.add(hold);
        final a = watch(GarmentCategory.top);
        await _settle();
        // Switched to Bottom before Top answered.
        a.close();
        final bottom = await first(GarmentCategory.bottom);
        hold.complete();
        await _settle();
        expect([for (final g in bottom.items) g.id], [100]);
        expect(ids(GarmentCategory.bottom), [100]);
        expect(current(GarmentCategory.bottom).total, 1);
      });
    });

    test('a category left behind is dropped; going back starts at page 1', () {
      return withBackend(() async {
        final sub = watch();
        await container.read(unstyledGarmentsProvider(null).future);
        await notifier().loadMore();
        sub.close();
        await _settle();
        final again = await first();
        expect(again.loadedPages, 1);
        expect(backend.requests.last, (category: null, page: 1, size: 20));
      });
    });

    test('closed: changes cost no request, and a reply after close is '
        'dropped', () {
      return withBackend(() async {
        final sub = watch();
        await container.read(unstyledGarmentsProvider(null).future);
        final hold = Completer<void>();
        backend.holds.add(hold);
        final loading = notifier().loadMore();
        await _settle();
        sub.close();
        await _settle();
        hold.complete();
        await loading;
        await GarmentService().updateGarment(_garment);
        await _settle();
        expect(backend.calls, 2);
      });
    });

    test('a sign-in (invalidate) never shows the previous account: loading '
        'state hides it, and the old reply lands nowhere', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        final old = notifier().loadMore();
        await _settle();

        backend.rows = [(500, 'Top')];
        container.invalidate(unstyledGarmentsProvider);
        expect(
          container.read(unstyledGarmentsProvider(null)).isLoading,
          isTrue,
        );
        final fresh = await container.read(
          unstyledGarmentsProvider(null).future,
        );
        expect([for (final g in fresh.items) g.id], [500]);

        hold.complete();
        await old;
        await _settle();
        expect(ids(), [500]);
        expect(current().total, 1);
      });
    });

    test('a reload whose session ended writes nothing', () {
      return withBackend(() async {
        await first();
        final hold = Completer<void>();
        backend.holds.add(hold);
        backend.rows = _tops(3);
        final refreshing = notifier().refresh();
        await _settle();
        await AuthStorage.clear();
        hold.complete();
        await refreshing;
        expect(ids(), hasLength(20));
        expect(
          container.read(unstyledGarmentsProvider(null)).hasError,
          isFalse,
        );
      });
    });

    test('auth expiry on a next page surfaces as a settled '
        'AuthExpiredException', () {
      return withBackend(() async {
        await first();
        backend.failNext = 401;
        await notifier().loadMore();
        expect(
          isSettledAuthExpiry(container.read(unstyledGarmentsProvider(null))),
          isTrue,
        );
      });
    });

    test('a failed first load is an error of this list only; invalidate '
        'retries it', () {
      return withBackend(() async {
        backend.failNext = 404;
        watch();
        await expectLater(
          container.read(unstyledGarmentsProvider(null).future),
          throwsA(anything),
        );
        container.invalidate(unstyledGarmentsProvider(null));
        final list = await container.read(
          unstyledGarmentsProvider(null).future,
        );
        expect(list.items, hasLength(20));
      });
    });
  });
}
