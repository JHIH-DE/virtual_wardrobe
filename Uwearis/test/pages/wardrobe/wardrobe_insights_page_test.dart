import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/common/cards/app_card_shell.dart';
import 'package:uwearis/features/widgets/common/fields/chip_tab_row.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';
import 'package:uwearis/features/widgets/common/overlays/empty_state_placeholder.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

Map<String, dynamic> _family(String family, Map<String, int> colors) => {
  'family': family,
  'count': colors.values.fold<int>(0, (s, c) => s + c),
  'colors': [
    for (final e in colors.entries) {'color': e.key, 'count': e.value},
  ],
};

Map<String, dynamic> _category(
  String category,
  int neutral,
  List<Map<String, dynamic>> families,
) => {
  'category': category,
  'garment_count': families.fold<int>(0, (s, f) => s + (f['count'] as int)),
  'neutral_count': neutral,
  'families': families,
};

/// 10 garments: Top 6 (black 3, white 1, blue 1, multicolor 1), Bottom 4
/// (navy 2, beige 1, unknown 1).
Map<String, dynamic> _insights({
  int total = 10,
  int styled = 6,
  double? rate = 0.6,
  int combinations = 4,
  List<Map<String, dynamic>>? families,
  int neutral = 7,
  List<Map<String, dynamic>>? byCategory,
}) {
  final unstyled = total - styled;
  return {
    'rules_version': 1,
    'generated_at': '2026-12-14T15:00:00+08:00',
    'summary': {
      'eligible_garment_count': total,
      'valid_outfit_count': combinations,
      'styled_garment_count': styled,
      'unstyled_garment_count': unstyled,
      'utilization_rate': rate,
    },
    'color_distribution': {
      'garment_count': total,
      'neutral_count': neutral,
      'families':
          families ??
          [
            _family('black', {'black': 3}),
            _family('blue', {'navy': 2, 'blue': 1}),
            _family('white', {'white': 1}),
            _family('brown', {'beige': 1}),
            _family('multicolor', {'multicolor': 1}),
            _family('unknown', {'unknown': 1}),
          ],
      'by_category':
          byCategory ??
          [
            _category('Top', 4, [
              _family('black', {'black': 3}),
              _family('white', {'white': 1}),
              _family('blue', {'blue': 1}),
              _family('multicolor', {'multicolor': 1}),
            ]),
            _category('Bottom', 3, [
              _family('blue', {'navy': 2}),
              _family('brown', {'beige': 1}),
              _family('unknown', {'unknown': 1}),
            ]),
            for (final c in ['Outer', 'Shoes', 'One-piece'])
              _category(c, 0, []),
          ],
    },
    'styling': {'limited_combination_count': 2},
    'opportunities': <Object>[],
  };
}

/// Serves [body] for every insights read and counts them.
class _Backend {
  Map<String, dynamic> body;
  int calls = 0;
  int? failNext;
  final requests = <String>[];

  _Backend(this.body);

  late final MockClient client = MockClient((request) async {
    requests.add('${request.method} ${request.url.path}');
    if (request.url.path.endsWith('/garments/insights')) {
      calls++;
      final fail = failNext;
      failNext = null;
      if (fail != null) {
        return jsonResponse({'success': false}, status: fail);
      }
      return jsonResponse(envelope(body));
    }
    if (request.url.path.endsWith('/garments/insights/unstyled')) {
      return jsonResponse(
        envelope({'items': <Object>[], 'total': 0, 'page': 1, 'size': 20}),
      );
    }
    return jsonResponse(envelope({'items': <Object>[]}));
  });
}

/// [finder] inside the Color Palette card (Unstyled has its own tabs).
Finder inPalette(Finder finder) => find.descendant(
  of: find.ancestor(
    of: find.byWidgetPredicate(
      (w) => w is Text && const {'Color Palette', '色彩組成'}.contains(w.data),
    ),
    matching: find.byType(AppCardShell),
  ),
  matching: finder,
);

void main() {
  setUp(setUpFakeAuth);

  Future<_Backend> openPage(
    WidgetTester tester,
    Map<String, dynamic> body, {
    bool tall = true,
  }) async {
    if (tall) {
      tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }
    final backend = _Backend(body);
    await http.runWithClient(() async {
      await pumpApp(tester, const WardrobeInsightsPage());
      await tester.pump();
      await tester.pump();
    }, () => backend.client);
    return backend;
  }

  testWidgets('opening the page sends the two reads and nothing else (no '
      'AI, no points)', (tester) async {
    final backend = await openPage(tester, _insights());
    expect(backend.requests, [
      'GET /api/v1/garments/insights',
      'GET /api/v1/garments/insights/unstyled',
    ]);
  });

  group('Wardrobe Overview', () {
    testWidgets('shows the summary', (tester) async {
      await openPage(tester, _insights());
      expect(find.text('Wardrobe Insights'), findsOneWidget);
      expect(find.text('Wardrobe Overview'), findsOneWidget);
      expect(find.text('Total Garments'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      expect(find.text('Outfit Combinations'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('Wardrobe Utilization'), findsOneWidget);
      expect(find.text('60%'), findsOneWidget);
      expect(find.text('6 styled · 4 unstyled'), findsOneWidget);
      expect(
        find.text('Share of your garments used in at least one saved outfit.'),
        findsOneWidget,
      );
    });

    testWidgets('all styled', (tester) async {
      await openPage(tester, _insights(styled: 10, rate: 1));
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('10 styled · 0 unstyled'), findsOneWidget);
    });

    testWidgets('none styled shows a real 0%', (tester) async {
      await openPage(tester, _insights(styled: 0, rate: 0, combinations: 0));
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('0 styled · 10 unstyled'), findsOneWidget);
    });

    testWidgets('a null rate shows a dash, never 0%', (tester) async {
      await openPage(tester, _insights(rate: null));
      expect(find.text('—'), findsOneWidget);
      expect(find.text('0%'), findsNothing);
    });

    testWidgets('an empty wardrobe shows one empty state and no 0% '
        'utilization', (tester) async {
      await openPage(
        tester,
        _insights(
          total: 0,
          styled: 0,
          rate: null,
          combinations: 0,
          neutral: 0,
          families: [],
          byCategory: [],
        ),
      );
      expect(find.text('Nothing to Analyze Yet'), findsOneWidget);
      expect(find.byType(EmptyStatePlaceholder), findsOneWidget);
      expect(find.text('Wardrobe Overview'), findsNothing);
      expect(find.text('Color Palette'), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('large counts are grouped', (tester) async {
      await openPage(tester, _insights(total: 1234, styled: 1000, rate: 0.81));
      expect(find.text('1,234'), findsOneWidget);
    });
  });

  group('Color Palette', () {
    List<String> listedColors(WidgetTester tester) => [
      for (final dot in tester.widgetList<ColorSwatchDot>(
        find.byType(ColorSwatchDot),
      ))
        dot.color?.name ?? 'unknown',
    ];

    testWidgets('opens on All: colours flattened, most first, the band in '
        'the same order', (tester) async {
      await openPage(tester, _insights());
      expect(
        tester
            .widget<SelectableChip>(
              inPalette(find.widgetWithText(SelectableChip, 'All')),
            )
            .selected,
        isTrue,
      );
      expect(listedColors(tester), [
        'black',
        'navy',
        'white',
        'beige',
        'blue',
        'multicolor',
      ], reason: 'ties in GarmentColor order; 6 shown before Show All');
      final band = tester.widget<ColorBand>(find.byType(ColorBand));
      expect(
        [for (final c in band.colors) (c.color?.name ?? 'unknown', c.count)],
        [
          ('black', 3),
          ('navy', 2),
          ('white', 1),
          ('beige', 1),
          ('blue', 1),
          ('multicolor', 1),
          ('unknown', 1),
        ],
        reason: 'the band always shows every colour',
      );
      expect(find.text('30%'), findsOneWidget, reason: 'black 3/10');
      expect(find.text('20%'), findsOneWidget, reason: 'navy 2/10');
      expect(find.text('10%'), findsNWidgets(4));
      expect(find.text('Neutral Colors'), findsNothing);
      expect(find.text('70%'), findsNothing, reason: 'no neutral share');
      expect(find.text('Navy Blue'), findsNothing, reason: 'no families');
    });

    testWidgets('Show All Colors lists the rest in place, Show Fewer folds '
        'them back', (tester) async {
      await openPage(tester, _insights());
      expect(find.text('Unidentified'), findsNothing);
      await tester.tap(find.text('Show All Colors (7)'));
      await tester.pump();
      expect(find.text('Unidentified'), findsOneWidget);
      expect(find.text('Multicolor'), findsOneWidget);
      final dots = tester.widgetList<ColorSwatchDot>(
        find.byType(ColorSwatchDot),
      );
      expect(dots.last.color, isNull, reason: 'unidentified last');
      await tester.tap(find.text('Show Fewer Colors'));
      await tester.pump();
      expect(find.text('Unidentified'), findsNothing);
    });

    testWidgets('switching category uses the same response — no new '
        'request', (tester) async {
      final backend = await openPage(tester, _insights());
      expect(backend.calls, 1);

      await tester.tap(
        inPalette(find.widgetWithText(SelectableChip, 'Bottom')),
      );
      await tester.pump();
      expect(backend.calls, 1);
      expect(listedColors(tester), ['navy', 'beige', 'unknown']);
      expect(find.text('50%'), findsOneWidget, reason: 'navy 2/4');
      expect(find.text('25%'), findsNWidgets(2));
      expect(find.text('Show All Colors (7)'), findsNothing);

      await tester.tap(inPalette(find.widgetWithText(SelectableChip, 'Top')));
      await tester.pump();
      expect(listedColors(tester), ['black', 'white', 'blue', 'multicolor']);
      expect(backend.calls, 1);
    });

    List<String> paletteTabs(WidgetTester tester) {
      final row = tester.widget<ChipTabRow<GarmentCategory?>>(
        inPalette(find.byType(ChipTabRow<GarmentCategory?>)),
      );
      return [for (final t in row.tabs) row.labelOf(t)];
    }

    testWidgets('categories follow My Closet order after All', (tester) async {
      await openPage(
        tester,
        _insights(
          byCategory: [
            for (final c in ['Top', 'Bottom', 'Outer', 'Shoes', 'One-piece'])
              _category(c, 1, [
                _family('black', {'black': 2}),
              ]),
          ],
        ),
      );
      expect(paletteTabs(tester), [
        'All',
        'Top',
        'Bottom',
        'Outer',
        'One-piece',
        'Shoes',
      ]);
    });

    testWidgets('a category without garments has no tab', (tester) async {
      await openPage(tester, _insights());
      expect(paletteTabs(tester), ['All', 'Top', 'Bottom']);
    });

    testWidgets('a picked category that empties falls back to All and '
        'stays there; the page stays', (tester) async {
      final backend = await openPage(tester, _insights());
      await tester.tap(inPalette(find.widgetWithText(SelectableChip, 'Top')));
      await tester.pump();
      expect(listedColors(tester), ['black', 'white', 'blue', 'multicolor']);

      backend.body = _insights(
        byCategory: [
          _category('Bottom', 3, [
            _family('blue', {'navy': 2}),
            _family('brown', {'beige': 1}),
            _family('unknown', {'unknown': 1}),
          ]),
        ],
      );
      await http.runWithClient(() async {
        await tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .onRefresh();
        await tester.pump();
      }, () => backend.client);
      expect(paletteTabs(tester), ['All', 'Bottom']);
      expect(
        tester
            .widget<SelectableChip>(
              inPalette(find.widgetWithText(SelectableChip, 'All')),
            )
            .selected,
        isTrue,
      );
      expect(find.byType(ColorBand), findsOneWidget);
      expect(find.text('Wardrobe Overview'), findsOneWidget);

      // Top fills again: its tab is back, the palette stays on All.
      backend.body = _insights();
      await http.runWithClient(() async {
        await tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .onRefresh();
        await tester.pump();
      }, () => backend.client);
      expect(paletteTabs(tester), ['All', 'Top', 'Bottom']);
      expect(
        tester
            .widget<SelectableChip>(
              inPalette(find.widgetWithText(SelectableChip, 'All')),
            )
            .selected,
        isTrue,
      );
    });

    testWidgets('a colour under 1% reads <1%, not 0%', (tester) async {
      await openPage(
        tester,
        _insights(
          total: 300,
          styled: 0,
          rate: 0,
          neutral: 299,
          families: [
            _family('black', {'black': 299}),
            _family('red', {'red': 1}),
          ],
        ),
      );
      expect(find.text('<1%'), findsOneWidget);
      expect(
        find.text('100%'),
        findsOneWidget,
        reason: 'the colour rows add up to 100 with red as <1%',
      );
    });

    testWidgets('shares never round to 0% or 100% that they are not', (
      tester,
    ) async {
      await openPage(
        tester,
        _insights(
          total: 300,
          styled: 299,
          rate: 299 / 300,
          neutral: 1,
          families: [
            _family('red', {'red': 299}),
            _family('black', {'black': 1}),
          ],
        ),
      );
      expect(find.text('99%'), findsOneWidget, reason: 'utilization');
      expect(find.text('<1%'), findsOneWidget, reason: 'the black row');
    });
  });

  testWidgets('a failed pull-to-refresh keeps the page and says so', (
    tester,
  ) async {
    final backend = await openPage(tester, _insights());
    backend.failNext = 404;
    await http.runWithClient(() async {
      await tester
          .widget<RefreshIndicator>(find.byType(RefreshIndicator))
          .onRefresh();
      await tester.pump();
    }, () => backend.client);
    expect(backend.calls, 2);
    expect(
      find.text("Couldn't refresh Wardrobe Insights. Please try again."),
      findsOneWidget,
    );
    expect(find.text('Wardrobe Overview'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a failed first load shows the error state, and Retry '
      'loads it', (tester) async {
    final backend = _Backend(_insights())..failNext = 404;
    await http.runWithClient(() async {
      await pumpApp(tester, const WardrobeInsightsPage());
      await tester.pump();
      await tester.pump();
      expect(find.text('Wardrobe Overview'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
    }, () => backend.client);
    expect(find.text('Wardrobe Overview'), findsOneWidget);
  });

  testWidgets('an unrecoverable 401 goes to the auth-expiry handler, not '
      'the error state', (tester) async {
    // /auth/refresh gets the generic `{'items': []}` body: no token pair.
    final backend = _Backend(_insights())..failNext = 401;
    await http.runWithClient(() async {
      await pumpApp(tester, const WardrobeInsightsPage());
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }, () => backend.client);
    expect(find.text('Session Expired'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  group('layout', () {
    setUpAll(loadAppFont);

    /// Enough colours that every row, the band and the Show All toggle show.
    final busy = _insights(
      total: 120,
      styled: 87,
      rate: 0.725,
      combinations: 1234,
      neutral: 70,
      families: [
        _family('black', {'black': 30}),
        _family('white', {'white': 18, 'cream': 4}),
        _family('grey', {'grey': 12, 'charcoal': 6}),
        _family('blue', {'navy': 10, 'blue': 5}),
        _family('brown', {'beige': 9, 'khaki': 3, 'brown': 2}),
        _family('green', {'olive': 4, 'green': 2}),
        _family('red', {'burgundy': 3, 'red': 2}),
        _family('pink', {'pink': 2}),
        _family('purple', {'purple': 2}),
        _family('yellow', {'yellow': 1}),
        _family('orange', {'orange': 1}),
        _family('multicolor', {'multicolor': 2}),
        _family('unknown', {'unknown': 1}),
      ],
    );

    for (final c in layoutCases) {
      testWidgets('${describeCase(c)}: no overflow, every colour readable', (
        tester,
      ) async {
        applyLayoutCase(tester, c, height: 3200);
        final backend = _Backend(busy);
        await http.runWithClient(() async {
          await pumpApp(tester, const WardrobeInsightsPage());
          await tester.pump();
          await tester.pump();
        }, () => backend.client);

        final toggle = find.textContaining(
          c.locale.languageCode == 'en' ? 'Show All Colors' : '顯示全部顏色',
        );
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pump();

        expect(find.byType(ColorSwatchDot), findsNWidgets(20));
        final percentages = find.textContaining('%');
        for (final e in percentages.evaluate()) {
          expect(isTruncated(tester, find.byWidget(e.widget)), isFalse);
        }
        final title = find.text(
          c.locale.languageCode == 'en' ? 'Outfit Combinations' : '穿搭組合',
        );
        expectNoBrokenWords(tester, title);
        expect(tester.takeException(), isNull);

        // A category switch keeps the layout valid too.
        final bottom = inPalette(
          find.widgetWithText(
            SelectableChip,
            c.locale.languageCode == 'en' ? 'Bottom' : '下身',
          ),
        );
        if (bottom.evaluate().isNotEmpty) {
          await tester.ensureVisible(bottom);
          await tester.tap(bottom);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('the two figures stack once a label no longer fits half '
        'the row', (tester) async {
      applyLayoutCase(tester, (
        width: 320,
        scale: 2.0,
        locale: const Locale('en'),
      ), height: 3200);
      final backend = _Backend(busy);
      await http.runWithClient(() async {
        await pumpApp(tester, const WardrobeInsightsPage());
        await tester.pump();
        await tester.pump();
      }, () => backend.client);
      final total = tester.getTopLeft(find.text('Total Garments'));
      final combos = tester.getTopLeft(find.text('Outfit Combinations'));
      expect(combos.dy, greaterThan(total.dy));
      expect(combos.dx, total.dx);
    });

    testWidgets('side by side at 390 / 1.0', (tester) async {
      applyLayoutCase(tester, (
        width: 390,
        scale: 1.0,
        locale: const Locale('en'),
      ), height: 3200);
      final backend = _Backend(busy);
      await http.runWithClient(() async {
        await pumpApp(tester, const WardrobeInsightsPage());
        await tester.pump();
        await tester.pump();
      }, () => backend.client);
      final total = tester.getTopLeft(find.text('Total Garments'));
      final combos = tester.getTopLeft(find.text('Outfit Combinations'));
      expect(combos.dy, total.dy);
      expect(combos.dx, greaterThan(total.dx));
    });
  });

  test('the palette lists the closet categories except socks and '
      'accessories', () {
    expect(
      WardrobeInsightsPage.paletteCategories.toSet(),
      {...GarmentCategory.values}
        ..removeAll({GarmentCategory.socks, GarmentCategory.accessory}),
    );
  });
}
