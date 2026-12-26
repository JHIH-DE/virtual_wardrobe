import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/closet_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/common/buttons/filter_button.dart';
import 'package:uwearis/features/widgets/common/fields/chip_tab_row.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';
import 'package:uwearis/features/widgets/garment/category_selector.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';

import '../../data/wardrobe_insights_test.dart' show insightsJson;
import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

Garment _garment(
  int id,
  GarmentCategory category,
  String color, {
  bool hidden = false,
}) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  color: color,
  isHidden: hidden,
);

void main() {
  setUp(setUpFakeAuth);
  setUpAll(loadAppFont);

  testWidgets('opening and closing Wardrobe Insights leaves My Closet as it '
      'was: category, colour filter, Show Hidden, scroll position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final garments = [
      _garment(1, GarmentCategory.top, 'White'),
      for (var i = 0; i < 24; i++)
        _garment(100 + i, GarmentCategory.bottom, i.isEven ? 'Black' : 'Navy'),
      _garment(200, GarmentCategory.bottom, 'Black', hidden: true),
    ];
    var insightsCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/garments/insights')) {
        insightsCalls++;
        return jsonResponse(envelope(insightsJson()));
      }
      return jsonResponse(envelope({'items': <Object>[]}));
    });

    late double scrolledTo;
    late List<int?> shownBefore;
    await http.runWithClient(() async {
      await pumpApp(
        tester,
        const ClosetPage(),
        overrides: [
          garmentsProvider.overrideWith(
            () => SeededGarmentsNotifier(garments, refreshReseeds: true),
          ),
        ],
      );
      await tester.pump();
      await tester.pump();

      // Bottom, Black only, hidden items shown, scrolled down.
      await tester.tap(find.widgetWithText(SelectableChip, 'Bottom'));
      await tester.pump();
      await tester.tap(find.byType(FilterButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pump();
      await tester.tap(find.widgetWithText(SelectableChip, 'Black').last);
      await tester.pump();
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(GarmentCard).first, const Offset(0, -300));
      await tester.pumpAndSettle();

      scrolledTo = gridPosition(tester);
      expect(scrolledTo, greaterThan(0));
      shownBefore = [
        for (final c in tester.widgetList<GarmentCard>(
          find.byType(GarmentCard),
        ))
          c.garment.id,
      ];
      expect(
        shownBefore.every((id) => id == 200 || (id! - 100).isEven),
        isTrue,
        reason: 'only black bottoms (and the hidden one)',
      );

      // The assistant opens it over the shell, with My Closet kept alive.
      unawaited(
        WardrobeInsightsPage.open(tester.element(find.byType(ClosetPage))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(WardrobeInsightsPage), findsOneWidget);
      expect(insightsCalls, 1);

      // Color Palette's and Unstyled's own categories (first and second
      // tab rows) change nothing in My Closet.
      final tabRows = find.byType(ChipTabRow<GarmentCategory?>);
      expect(tabRows, findsNWidgets(2));
      for (final (row, label) in [
        (tabRows.first, 'Top'),
        (tabRows.last, 'Top'),
      ]) {
        final chip = find.descendant(
          of: row,
          matching: find.widgetWithText(SelectableChip, label),
        );
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      await tester.pageBack();
      await tester.pumpAndSettle();
    }, () => client);

    expect(find.byType(WardrobeInsightsPage), findsNothing);
    expect(find.byType(ClosetPage), findsOneWidget, reason: 'no second one');
    expect(
      tester
          .widget<CategorySelector>(find.byType(CategorySelector))
          .selectedCategory,
      GarmentCategory.bottom,
    );
    expect(
      tester.widget<FilterButton>(find.byType(FilterButton)).isFiltered,
      isTrue,
    );
    final filter = tester.widget<FilterButton>(find.byType(FilterButton));
    expect(
      (filter.leading.single as FilterSwitchSection).value,
      isTrue,
      reason: 'Show Hidden Items stays on',
    );
    expect(gridPosition(tester), scrolledTo);
    final shownAfter = [
      for (final c in tester.widgetList<GarmentCard>(find.byType(GarmentCard)))
        c.garment.id,
    ];
    expect(shownAfter, shownBefore);
  });
}

/// The garment grid's scroll offset (the category row scrolls sideways).
double gridPosition(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(ClosetPage),
        matching: find.byType(Scrollable),
      ),
    )
    .singleWhere((s) => s.position.axis == Axis.vertical)
    .position
    .pixels;
