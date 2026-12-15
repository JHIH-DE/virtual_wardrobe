import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/common/cards/app_card_shell.dart';
import 'package:uwearis/features/widgets/common/fields/chip_tab_row.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';
import 'package:uwearis/features/widgets/common/images/app_spinner.dart';
import 'package:uwearis/features/widgets/garment/garment_image.dart';
import 'package:uwearis/features/widgets/garment/garment_list_card.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

/// Downloads under `/broken/` fail (an expired or missing image); every
/// other one never answers, so cards stay on their placeholder.
class _ImageCacheManager extends Fake implements BaseCacheManager {
  final requested = <String>[];

  @override
  Future<FileInfo?> getFileFromMemory(String key) async => null;

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    requested.add(url);
    if (url.contains('/broken/')) {
      return Stream.error(const HttpExceptionWithStatus(403, 'expired'));
    }
    return StreamController<FileResponse>().stream;
  }
}

final _images = _ImageCacheManager();

Map<String, dynamic> _categoryRow(String category, int count) => {
  'category': category,
  'garment_count': count,
  'neutral_count': 0,
  'families': [
    if (count > 0)
      {
        'family': 'black',
        'count': count,
        'colors': [
          {'color': 'black', 'count': count},
        ],
      },
  ],
};

/// 60 garments: Top 50, Bottom 10; every other category empty.
Map<String, dynamic> _insights() => {
  'rules_version': 1,
  'generated_at': '2026-12-14T15:00:00+08:00',
  'summary': {
    'eligible_garment_count': 60,
    'valid_outfit_count': 3,
    'styled_garment_count': 10,
    'unstyled_garment_count': 50,
    'utilization_rate': 0.1667,
  },
  'color_distribution': {
    'garment_count': 60,
    'neutral_count': 60,
    'families': [
      {
        'family': 'black',
        'count': 60,
        'colors': [
          {'color': 'black', 'count': 60},
        ],
      },
    ],
    'by_category': [
      _categoryRow('Top', 50),
      _categoryRow('Bottom', 10),
      for (final c in ['Outer', 'One-piece', 'Shoes', 'Socks', 'Accessory'])
        _categoryRow(c, 0),
    ],
  },
  'styling': {'limited_combination_count': 0},
  'opportunities': <Object>[],
};

class _Row {
  final int id;
  final String category;
  final String name;
  final String? colorKey;
  final bool brokenImage;

  /// The backend couldn't sign this image: `image_url` and its key are null.
  final bool unsigned;

  /// Served without a usable id (a malformed row).
  final bool badId;

  const _Row(
    this.id, {
    this.badId = false,
    this.category = 'Top',
    String? name,
    this.colorKey = 'black',
    this.brokenImage = false,
    this.unsigned = false,
  }) : name = name ?? 'Garment $id';

  Map<String, dynamic> toJson() => {
    'id': badId ? null : id,
    'name': name,
    'category': category,
    'sub_category': null,
    'style': null,
    'color': colorKey,
    'color_key': colorKey,
    'color_family': colorKey,
    'image_url': unsigned
        ? null
        : brokenImage
        ? 'https://example.com/broken/$id.jpg'
        : 'https://example.com/ok/$id.jpg',
    'image_cache_key': unsigned ? null : 'key-$id',
    'created_at': '2026-12-01T10:00:00+08:00',
  };
}

List<_Row> _rows(int count, {int from = 1, String category = 'Top'}) => [
  for (var i = 0; i < count; i++) _Row(from + i, category: category),
];

class _Backend {
  List<_Row> rows;
  final unstyled = <Uri>[];
  int insightsCalls = 0;
  final garmentReads = <int>[];

  /// Unstyled replies wait on these, in order of arrival.
  final List<Completer<void>> holds = [];

  /// Garment reads wait on this when set.
  Completer<void>? garmentHold;
  int? failNextUnstyled;

  /// Garment ids that 404 (deleted elsewhere).
  final gone = <int>{};

  _Backend(this.rows);

  late final MockClient client = MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/garments/insights')) {
      insightsCalls++;
      return jsonResponse(envelope(_insights()));
    }
    if (path.endsWith('/garments/insights/unstyled')) {
      unstyled.add(request.url);
      final q = request.url.queryParameters;
      final category = q['category'];
      final page = int.parse(q['page']!);
      final size = int.parse(q['size']!);
      final matching = [
        for (final r in rows)
          if (category == null || r.category == category) r,
      ];
      final fail = failNextUnstyled;
      failNextUnstyled = null;
      if (holds.isNotEmpty) await holds.removeAt(0).future;
      if (fail != null) {
        return jsonResponse({
          'success': false,
          'error_code': 'X',
          'message': 'x',
        }, status: fail);
      }
      return jsonResponse(
        envelope({
          'items': [
            for (final r in matching.skip((page - 1) * size).take(size))
              r.toJson(),
          ],
          'total': matching.length,
          'page': page,
          'size': size,
        }),
      );
    }
    final garment = RegExp(r'/garments/(\d+)$').firstMatch(path);
    if (request.method == 'GET' && garment != null) {
      final id = int.parse(garment.group(1)!);
      garmentReads.add(id);
      if (garmentHold != null) await garmentHold!.future;
      if (gone.contains(id)) {
        return jsonResponse({
          'success': false,
          'error_code': 'GARMENT_NOT_FOUND',
          'message': 'not found',
        }, status: 404);
      }
      return jsonResponse(
        envelope({
          'id': id,
          'name': 'Garment $id',
          'category': 'Top',
          'color': 'Black',
          'image_url': '',
        }),
      );
    }
    return jsonResponse(envelope({'items': <Object>[]}));
  });
}

/// [finder] inside the Unstyled card.
Finder inUnstyled(Finder finder) => find.descendant(
  of: find.ancestor(
    of: find.byWidgetPredicate(
      (w) => w is Text && const {'Not Yet Styled', '尚未搭配'}.contains(w.data),
    ),
    matching: find.byType(AppCardShell),
  ),
  matching: finder,
);

Finder _unstyledChip(String label) =>
    inUnstyled(find.widgetWithText(SelectableChip, label));

List<int> _cardIds(WidgetTester tester) => [
  for (final e
      in find
          .descendant(
            of: find.byType(UnstyledCarousel),
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.button == true,
            ),
          )
          .evaluate())
    if ((e.widget as Semantics).properties.label case final String label
        when label.startsWith('Garment '))
      int.parse(label.substring(8).split(',').first),
];

/// The first card whose photo is on screen (cards just off the leading
/// edge are built too).
int _firstVisibleId(WidgetTester tester) {
  final left = tester.getRect(find.byType(UnstyledCarousel)).left;
  final cards = find.descendant(
    of: find.byType(UnstyledCarousel),
    matching: find.byType(UnstyledGarmentCard),
  );
  for (final e in cards.evaluate()) {
    final card = e.widget as UnstyledGarmentCard;
    if (tester.getRect(find.byWidget(card)).right > left + 1) {
      return card.garment.id;
    }
  }
  throw StateError('no card on screen');
}

ScrollPosition _carouselPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(UnstyledCarousel),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

void main() {
  setUpAll(() {
    CachedNetworkImageProvider.defaultCacheManager = _images;
  });

  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
    GarmentService().clearGarmentCache();
    _images.requested.clear();
    // Same cache keys across tests: a pending load would be reused.
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  late _Backend backend;

  Future<void> run(WidgetTester tester, Future<void> Function() body) =>
      http.runWithClient(body, () => backend.client);

  Future<void> openPage(
    WidgetTester tester, {
    List<_Row>? rows,
    List<Garment>? closet,
    double height = 2400,
  }) async {
    tester.view.physicalSize = Size(390 * 3, height * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    backend = _Backend(rows ?? _rows(45));
    await run(tester, () async {
      await pumpApp(
        tester,
        const WardrobeInsightsPage(),
        overrides: [
          if (closet != null)
            garmentsProvider.overrideWith(() => SeededGarmentsNotifier(closet)),
        ],
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
    });
  }

  Future<void> tapUnstyledCategory(WidgetTester tester, String label) async {
    final chip = _unstyledChip(label);
    await tester.scrollUntilVisible(
      chip,
      100,
      scrollable: find.descendant(
        of: inUnstyled(find.byType(ChipTabRow<GarmentCategory?>)),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
  }

  testWidgets('Unstyled comes after Overview and Color Palette; the count '
      "is the backend's total, not the page", (tester) async {
    await openPage(tester);
    final overview = tester.getTopLeft(find.text('Wardrobe Overview')).dy;
    final palette = tester.getTopLeft(find.text('Color Palette')).dy;
    final unstyled = tester.getTopLeft(find.text('Not Yet Styled')).dy;
    expect(overview < palette && palette < unstyled, isTrue);
    expect(find.text('45 items'), findsOneWidget);
    expect(backend.unstyled.single.queryParameters, {
      'page': '1',
      'size': '20',
    });
    expect(
      tester.widget<SelectableChip>(_unstyledChip('All')).selected,
      isTrue,
    );
  });

  testWidgets('its categories follow My Closet order after All', (
    tester,
  ) async {
    await openPage(tester);
    final row = tester.widget<ChipTabRow<GarmentCategory?>>(
      inUnstyled(find.byType(ChipTabRow<GarmentCategory?>)),
    );
    expect(
      [for (final t in row.tabs) row.labelOf(t)],
      [
        'All',
        'Top',
        'Bottom',
        'Outer',
        'One-piece',
        'Shoes',
        'Socks',
        'Accessory',
      ],
    );
  });

  testWidgets('switching category shows neither the old items nor the old '
      'total while the new one loads', (tester) async {
    await openPage(
      tester,
      rows: [
        ..._rows(30),
        ..._rows(5, from: 100, category: 'Bottom'),
      ],
    );
    expect(find.text('35 items'), findsOneWidget);
    final hold = Completer<void>();
    backend.holds.add(hold);
    await run(tester, () async {
      await tapUnstyledCategory(tester, 'Bottom');
      expect(backend.unstyled.last.queryParameters['category'], 'Bottom');
      expect(find.text('35 items'), findsNothing);
      expect(find.byType(UnstyledCarousel), findsNothing);
      expect(inUnstyled(find.byType(AppSpinner)), findsOneWidget);
      hold.complete();
      await tester.pump();
      await tester.pump();
    });
    expect(find.text('5 items'), findsOneWidget);
    expect(_cardIds(tester).every((id) => id >= 100), isTrue);
    // Color Palette's own category didn't move.
    final palette = find.descendant(
      of: find.ancestor(
        of: find.text('Color Palette'),
        matching: find.byType(AppCardShell),
      ),
      matching: find.widgetWithText(SelectableChip, 'All'),
    );
    expect(tester.widget<SelectableChip>(palette).selected, isTrue);
  });

  testWidgets('an empty category says it has no garments, never that '
      'they are all styled', (tester) async {
    await openPage(tester);
    await run(tester, () async {
      await tapUnstyledCategory(tester, 'Socks');
      await tester.pump();
    });
    expect(find.text('No items in this category'), findsWidgets);
    expect(find.text('All items are styled'), findsNothing);
    expect(find.byType(UnstyledCarousel), findsNothing);
  });

  testWidgets('a category with garments, all styled, says so', (tester) async {
    await openPage(tester, rows: _rows(3, category: 'Bottom'));
    await run(tester, () async {
      await tapUnstyledCategory(tester, 'Top');
      await tester.pump();
    });
    expect(find.text('All items are styled'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
  });

  testWidgets('All with nothing unstyled', (tester) async {
    await openPage(tester, rows: const []);
    expect(find.text('All items are styled'), findsOneWidget);
    expect(find.text('Wardrobe Overview'), findsOneWidget);
  });

  testWidgets('a single item shows one card and no next-page tile', (
    tester,
  ) async {
    await openPage(tester, rows: _rows(1));
    expect(find.text('1 item'), findsOneWidget);
    expect(_cardIds(tester), [1]);
    expect(
      find.descendant(
        of: find.byType(UnstyledCarousel),
        matching: find.byType(AppSpinner),
      ),
      findsNothing,
    );
  });

  testWidgets('about 2.5 cards show at 390, so the next one peeks in', (
    tester,
  ) async {
    await openPage(tester);
    final carousel = tester.getRect(find.byType(UnstyledCarousel));
    final first = tester.getRect(
      find
          .descendant(
            of: find.byType(UnstyledCarousel),
            matching: find.byType(UnstyledGarmentCard),
          )
          .first,
    );
    expect(first.width, inInclusiveRange(110, 124));
    final visible = carousel.width / (first.width + UnstyledCarousel.gap);
    expect(visible, inInclusiveRange(2.3, 3.1));
  });

  testWidgets('scrolling near the end asks for the next page once; a '
      'spinner shows meanwhile, not a full-section load', (tester) async {
    await openPage(tester);
    final hold = Completer<void>();
    backend.holds.add(hold);
    await run(tester, () async {
      final position = _carouselPosition(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      expect(backend.unstyled, hasLength(2));
      expect(backend.unstyled.last.queryParameters['page'], '2');
      expect(find.text('45 items'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(UnstyledCarousel),
          matching: find.byType(AppSpinner),
        ),
        findsOneWidget,
      );
      hold.complete();
      await tester.pump();
      await tester.pump();
    });
    final position = _carouselPosition(tester);
    expect(position.pixels, greaterThan(0), reason: 'kept its place');
    await run(tester, () async {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      await tester.pump();
    });
    expect(backend.unstyled.map((u) => u.queryParameters['page']), [
      '1',
      '2',
      '3',
    ]);
    await run(tester, () async {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
    });
    expect(backend.unstyled, hasLength(3), reason: 'no page after the last');
    expect(_cardIds(tester).last, 45);
  });

  testWidgets('the pages read survive scrolling the section away and '
      'back', (tester) async {
    await openPage(tester, height: 400);
    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    await run(tester, () async {
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      final carousel = _carouselPosition(tester);
      carousel.jumpTo(carousel.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(backend.unstyled, hasLength(2));
      page.jumpTo(0);
      await tester.pump();
      await tester.pump();
      page.jumpTo(page.maxScrollExtent);
      await tester.pump();
      await tester.pump();
    });
    expect(backend.unstyled, hasLength(2), reason: 'no re-read from page 1');
    expect(_carouselPosition(tester).pixels, greaterThan(0));
    expect(
      tester
          .widget<UnstyledCarousel>(find.byType(UnstyledCarousel))
          .garments
          .items,
      hasLength(40),
    );
  });

  testWidgets('a first page of only unreadable rows reads on instead of '
      'saying everything is styled', (tester) async {
    await openPage(
      tester,
      rows: [
        for (var i = 1; i <= 20; i++) _Row(i, badId: true),
        ..._rows(15, from: 21),
      ],
    );
    await run(tester, () async {
      await tester.pump();
      await tester.pump();
      await tester.pump();
    });
    expect(backend.unstyled.map((u) => u.queryParameters['page']), ['1', '2']);
    expect(find.text('All items are styled'), findsNothing);
    expect(_cardIds(tester).first, 21);
  });

  testWidgets('every row unreadable: a load failure with Retry, not '
      '"all styled"', (tester) async {
    await openPage(
      tester,
      rows: [for (var i = 1; i <= 3; i++) _Row(i, badId: true)],
    );
    expect(find.text('All items are styled'), findsNothing);
    expect(inUnstyled(find.text("Couldn't load these items.")), findsOneWidget);
    expect(inUnstyled(find.text('Retry')), findsOneWidget);
  });

  testWidgets('a failed next page keeps the cards and offers a local '
      'retry', (tester) async {
    await openPage(tester);
    backend.failNextUnstyled = 404;
    await run(tester, () async {
      final position = _carouselPosition(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    });
    expect(find.text("Couldn't load more"), findsOneWidget);
    expect(backend.unstyled, hasLength(2), reason: 'not retried on its own');
    expect(find.text('Wardrobe Overview'), findsOneWidget);
    await run(tester, () async {
      await tester.tap(find.text("Couldn't load more"));
      await tester.pump();
      await tester.pump();
    });
    expect(backend.unstyled, hasLength(3));
    expect(find.text("Couldn't load more"), findsNothing);
  });

  testWidgets('a failed first read is local to the section; Retry reads '
      'again', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    backend = _Backend(_rows(3))..failNextUnstyled = 404;
    await run(tester, () async {
      await pumpApp(tester, const WardrobeInsightsPage());
      await tester.pump();
      await tester.pump();
      await tester.pump();
    });
    expect(find.text("Couldn't load these items."), findsOneWidget);
    expect(find.text('Wardrobe Overview'), findsOneWidget);
    expect(find.text('Color Palette'), findsOneWidget);
    await run(tester, () async {
      await tester.tap(inUnstyled(find.text('Retry')));
      await tester.pump();
      await tester.pump();
    });
    expect(_cardIds(tester), [1, 2, 3]);
  });

  testWidgets('pull to refresh re-reads the counts and the list once each', (
    tester,
  ) async {
    await openPage(tester);
    await run(tester, () async {
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
    });
    expect(backend.insightsCalls, 2);
    expect(backend.unstyled, hasLength(2));
  });

  testWidgets('a reload keeps the first card on screen in place, by id', (
    tester,
  ) async {
    await openPage(tester);
    final position = _carouselPosition(tester);
    final stride =
        tester.getSize(find.byType(UnstyledGarmentCard).first).width +
        UnstyledCarousel.gap;
    position.jumpTo(20 + 9 * stride);
    await tester.pump();
    expect(_firstVisibleId(tester), 10);
    // Garments 1 and 2 got styled.
    backend.rows = _rows(43, from: 3);
    await run(tester, () async {
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      await tester.pump();
    });
    expect(find.text('43 items'), findsOneWidget);
    expect(_firstVisibleId(tester), 10);
  });

  testWidgets('a reload that removes the first card on screen moves to the '
      'next one still there', (tester) async {
    await openPage(tester);
    final position = _carouselPosition(tester);
    final stride =
        tester.getSize(find.byType(UnstyledGarmentCard).first).width +
        UnstyledCarousel.gap;
    position.jumpTo(20 + 9 * stride);
    await tester.pump();
    backend.rows = [
      for (final r in _rows(45))
        if (r.id != 10) r,
    ];
    await run(tester, () async {
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      await tester.pump();
    });
    expect(_firstVisibleId(tester), 11);
  });

  testWidgets('an anchor past the first 100 falls back to the end of what '
      'reloaded, and scrolling on reads page 6 at size 20', (tester) async {
    await openPage(tester, rows: _rows(150));
    final position = _carouselPosition(tester);
    await run(tester, () async {
      for (var i = 0; i < 12; i++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
        await tester.pump();
      }
    });
    expect(backend.unstyled.length, greaterThanOrEqualTo(7));
    final stride =
        tester.getSize(find.byType(UnstyledGarmentCard).first).width +
        UnstyledCarousel.gap;
    position.jumpTo(20 + 109 * stride);
    await tester.pump();
    expect(_firstVisibleId(tester), 110);
    final before = backend.unstyled.length;
    backend.rows = _rows(149, from: 2);
    await run(tester, () async {
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump();
    });
    expect(tester.takeException(), isNull);
    expect(backend.unstyled[before].queryParameters, {
      'page': '1',
      'size': '100',
    });
    // At the end of the 100 it kept, so the next page is asked for.
    expect(backend.unstyled[before + 1].queryParameters, {
      'page': '6',
      'size': '20',
    });
    expect(_firstVisibleId(tester), greaterThanOrEqualTo(95));
    final ids = _cardIds(tester);
    expect(ids.toSet(), hasLength(ids.length));
  });

  group('opening a garment', () {
    testWidgets('reads it by id and opens Garment Details; a double tap '
        'reads once', (tester) async {
      await openPage(tester, rows: _rows(3));
      final hold = Completer<void>();
      backend.garmentHold = hold;
      await run(tester, () async {
        await tester.tap(find.text('Garment 2'));
        await tester.pump();
        await tester.tap(find.text('Garment 2'));
        await tester.pump();
        hold.complete();
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      });
      expect(backend.garmentReads, [2]);
      final page = tester.widget<GarmentDetailsPage>(
        find.byType(GarmentDetailsPage),
      );
      expect(page.initialGarment.id, 2);
    });

    testWidgets("uses the loaded closet's copy without a read", (tester) async {
      const closet = [
        Garment(
          id: 2,
          name: 'From closet',
          category: GarmentCategory.top,
          subCategory: '',
          uploadUrl: '',
          objectName: '',
          imageUrl: '',
        ),
      ];
      await openPage(tester, rows: _rows(3), closet: closet);
      await run(tester, () async {
        // The closet is watched elsewhere in the app; here it's read once.
        final container = ProviderScope.containerOf(
          tester.element(find.byType(WardrobeInsightsPage)),
        );
        await container.read(garmentsProvider.future);
        await tester.tap(find.text('Garment 2'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      });
      expect(backend.garmentReads, isEmpty);
      expect(
        tester
            .widget<GarmentDetailsPage>(find.byType(GarmentDetailsPage))
            .initialGarment
            .name,
        'From closet',
      );
    });

    testWidgets('a garment gone elsewhere says so and re-reads the list', (
      tester,
    ) async {
      await openPage(tester, rows: _rows(3));
      backend.gone.add(2);
      backend.rows = [_rows(3)[0], _rows(3)[2]];
      await run(tester, () async {
        await tester.tap(find.text('Garment 2'));
        await tester.pump();
        await tester.pump();
        await tester.pump();
      });
      expect(find.byType(GarmentDetailsPage), findsNothing);
      expect(find.text('This item is no longer available.'), findsOneWidget);
      expect(backend.unstyled, hasLength(2));
      expect(_cardIds(tester), [1, 3]);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('leaving the page before the read lands opens nothing', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      backend = _Backend(_rows(3));
      final hold = Completer<void>();
      await run(tester, () async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => WardrobeInsightsPage.open(context),
              child: const Text('open'),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        backend.garmentHold = hold;
        await tester.tap(find.text('Garment 2'));
        await tester.pump();
        await tester.pageBack();
        await tester.pumpAndSettle();
        hold.complete();
        await tester.pump();
        await tester.pump();
        await tester.pumpAndSettle();
      });
      expect(find.byType(GarmentDetailsPage), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  testWidgets('one broken image stays in its own card: the others and the '
      'page are fine, and its URL is re-fetched at most once', (tester) async {
    await openPage(
      tester,
      rows: [const _Row(1), const _Row(2, brokenImage: true), const _Row(3)],
    );
    await run(tester, () async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    expect(tester.takeException(), isNull);
    expect(_cardIds(tester), [1, 2, 3]);
    expect(
      find.descendant(
        of: find.byType(UnstyledCarousel),
        matching: find.byIcon(Icons.broken_image),
      ),
      findsOneWidget,
    );
    expect(backend.garmentReads.where((id) => id == 2).length, 1);
    expect(find.text('Wardrobe Overview'), findsOneWidget);
  });

  testWidgets('an image the backend could not sign (null URL) shows the '
      'placeholder in its own card only, with no request for it', (
    tester,
  ) async {
    await openPage(
      tester,
      rows: [
        const _Row(1, unsigned: true),
        const _Row(2),
        const _Row(3, unsigned: true),
      ],
    );
    await run(tester, () async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    expect(tester.takeException(), isNull);
    expect(_cardIds(tester), [1, 2, 3]);
    expect(find.text('3 items'), findsOneWidget);
    for (final id in [1, 3]) {
      final card = find.byWidgetPredicate(
        (w) => w is UnstyledGarmentCard && w.garment.id == id,
      );
      expect(
        find.descendant(
          of: card,
          matching: find.byIcon(Icons.image_not_supported),
        ),
        findsOneWidget,
      );
    }
    expect(
      find.descendant(
        of: find.byType(UnstyledCarousel),
        matching: find.byIcon(Icons.image_not_supported),
      ),
      findsNWidgets(2),
    );
    expect(backend.garmentReads, isNot(contains(1)));
    expect(backend.garmentReads, isNot(contains(3)));
  });

  test('no copy says "never worn" (the list is about outfits, not wear)', () {
    for (final f in ['app_en.arb', 'app_zh.arb', 'app_zh_TW.arb']) {
      final text = File('lib/l10n/$f').readAsStringSync();
      final unstyled = RegExp(
        r'"wardrobeUnstyled[^"]*":\s*"([^"]*)"',
      ).allMatches(text).map((m) => m.group(1)!).join('\n');
      expect(unstyled, isNotEmpty);
      for (final banned in ['未穿過', '從未穿著', 'never worn', 'unworn']) {
        expect(unstyled.toLowerCase().contains(banned), isFalse, reason: f);
      }
    }
  });

  group('layout', () {
    setUpAll(loadAppFont);

    final rows = [
      const _Row(
        1,
        name: 'An extraordinarily long garment name that cannot fit one line',
      ),
      const _Row(2, colorKey: 'multicolor'),
      const _Row(3, colorKey: null),
      const _Row(4, colorKey: 'burgundy'),
      const _Row(5, name: '超長的衣物名稱超長的衣物名稱超長的衣物名稱'),
      ..._rows(20, from: 6),
    ];

    for (final c in layoutCases) {
      testWidgets('${describeCase(c)}: cards, empty state and next-page '
          'error fit', (tester) async {
        applyLayoutCase(tester, c, height: 3200);
        backend = _Backend(rows);
        await run(tester, () async {
          await pumpApp(tester, const WardrobeInsightsPage());
          await tester.pump();
          await tester.pump();
          await tester.pump();
        });
        expect(tester.takeException(), isNull);
        final name = find.textContaining('An extraordinarily long');
        expect(isTruncated(tester, name), isTrue);

        // Next page fails: its retry tile fits as well.
        backend.failNextUnstyled = 404;
        await run(tester, () async {
          final position = _carouselPosition(tester);
          position.jumpTo(position.maxScrollExtent);
          await tester.pump();
          await tester.pump();
          await tester.pump();
          position.jumpTo(position.maxScrollExtent);
          await tester.pump();
        });
        expect(tester.takeException(), isNull);

        final socks = c.locale.languageCode == 'en' ? 'Socks' : '襪子';
        await run(tester, () async {
          await tapUnstyledCategory(tester, socks);
          await tester.pump();
        });
        expect(tester.takeException(), isNull);
      });
    }

    final nameRows = [
      rows[0],
      rows[4],
      const _Row(2, colorKey: 'multicolor', name: 'Patchwork Jacket'),
      const _Row(3, colorKey: null, name: 'Mystery'),
      ..._rows(20, from: 6),
    ];
    final nameCases = [
      ...layoutCases,
      for (final width in [390.0, 320.0])
        for (final scale in [1.0, 1.3, 2.0])
          (width: width, scale: scale, locale: const Locale('zh')),
    ];
    for (final c in nameCases) {
      testWidgets('${describeCase(c)}: a long name takes '
          '${c.scale >= GarmentListCard.twoLineNameScale ? 'two lines' : 'one line'}'
          ', cards stay one height with square photos', (tester) async {
        applyLayoutCase(tester, c, height: 3200);
        backend = _Backend(nameRows);
        await run(tester, () async {
          await pumpApp(tester, const WardrobeInsightsPage());
          await tester.pump();
          await tester.pump();
          await tester.pump();
        });
        expect(tester.takeException(), isNull);

        final lines = c.scale >= GarmentListCard.twoLineNameScale ? 2 : 1;
        for (final long in ['An extraordinarily long', '超長的衣物名稱']) {
          final name = find.textContaining(long);
          expect(renderedLineCount(tester, name), lines, reason: long);
          expect(isTruncated(tester, name), isTrue, reason: long);
        }

        final carousel = find.byType(UnstyledCarousel);
        final cards = find.descendant(
          of: carousel,
          matching: find.byType(UnstyledGarmentCard),
        );
        expect(cards, findsAtLeastNWidgets(3));
        final heights = {
          for (final e in cards.evaluate())
            (e.renderObject! as RenderBox).size.height,
        };
        expect(heights, hasLength(1));
        final width = tester.widget<UnstyledCarousel>(carousel).cardWidth;
        for (final e in cards.evaluate()) {
          final card = find.byWidget(e.widget);
          final rect = tester.getRect(card);
          final slot = tester.getRect(carousel);
          expect(rect.top, greaterThanOrEqualTo(slot.top - 0.5));
          expect(rect.bottom, lessThanOrEqualTo(slot.bottom + 0.5));
          final photo = find.descendant(
            of: card,
            matching: find.byType(GarmentImage),
          );
          final box = tester.getRect(
            find.ancestor(of: photo, matching: find.byType(Container)).first,
          );
          expect(box.width, closeTo(box.height, 0.01));
          expect(tester.getSize(card).width, closeTo(width, 0.01));
        }
        // Every colour row starts at the same height, one- or two-line name.
        final dots = find.descendant(
          of: carousel,
          matching: find.byType(ColorSwatchDot),
        );
        final tops = {
          for (final e in dots.evaluate())
            tester.getTopLeft(find.byWidget(e.widget)).dy.toStringAsFixed(1),
        };
        expect(tops, hasLength(1));
      });
    }
  });
}
