import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_action_card.dart';
import 'package:uwearis/features/widgets/garment/outfit_garment_row.dart';

import '../helpers/widget_harness.dart';

void main() {
  Widget list(List<String> names) => Scaffold(
    body: OutfitGarmentList(
      title: 'Garments',
      rows: [
        for (final n in names)
          SizedBox(key: ValueKey(n), height: 60, child: Text(n)),
      ],
    ),
  );

  /// Whether each hairline between rows shows, top to bottom.
  List<bool> shownDividers(WidgetTester tester) => [
    for (final d in tester.widgetList<Divider>(
      find.descendant(
        of: find.byType(OutfitGarmentList),
        matching: find.byType(Divider),
      ),
    ))
      d.color != Colors.transparent && d.color == AppColors.borderSubtle,
  ];

  void slide(WidgetTester tester, String name, bool isSlid) =>
      SwipeActionSlideNotification(
        isSlid,
      ).dispatch(tester.element(find.text(name)));

  testWidgets('a slid row keeps its hidden hairlines when a row is added '
      'above it, and shows them again once it closes', (tester) async {
    await pumpApp(tester, list(['A', 'B', 'C']));
    slide(tester, 'B', true);
    await tester.pump();
    expect(shownDividers(tester), [false, false]);

    await pumpApp(tester, list(['X', 'A', 'B', 'C']));
    expect(shownDividers(tester), [true, false, false]);

    slide(tester, 'B', false);
    await tester.pump();
    expect(shownDividers(tester), [true, true, true]);
  });

  testWidgets('a removed slid row leaves no hairline hidden', (tester) async {
    await pumpApp(tester, list(['A', 'B', 'C']));
    slide(tester, 'B', true);
    await tester.pump();

    await pumpApp(tester, list(['A', 'C']));
    expect(shownDividers(tester), [true]);
  });
}
