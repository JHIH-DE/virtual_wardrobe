import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_action_card.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_row_list.dart';

import '../helpers/widget_harness.dart';

void main() {
  testWidgets('an open row stays open when the row above it is removed, and '
      'its hairlines come back once it closes', (tester) async {
    var names = ['A', 'B', 'C'];
    late StateSetter rebuild;
    await pumpApp(
      tester,
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return SwipeRowList(
              rows: [
                for (final name in names)
                  SwipeActionCard(
                    key: ValueKey(name),
                    actions: [
                      SwipeAction(
                        icon: Icons.delete_outline,
                        label: 'Delete $name',
                        onPressed: () {},
                      ),
                    ],
                    child: SizedBox(
                      height: 64,
                      width: double.infinity,
                      child: Text(name, textAlign: TextAlign.center),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
    int hiddenDividers() => tester
        .widgetList<Divider>(find.byType(Divider))
        .where((d) => d.color == Colors.transparent)
        .length;

    await tester.drag(find.text('B'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(hiddenDividers(), 2);

    rebuild(() => names = ['B', 'C']);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(hiddenDividers(), 1);

    await tester.tapAt(const Offset(200, 500));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    expect(hiddenDividers(), 0);
  });
}
