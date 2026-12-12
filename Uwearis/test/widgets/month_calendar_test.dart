import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/month_calendar.dart';

import '../helpers/widget_harness.dart';

void main() {
  Widget calendar({
    required DateTime month,
    DateTime? firstMonth,
    DateTime? lastMonth,
    ValueChanged<DateTime>? onMonthChanged,
  }) => Scaffold(
    body: SizedBox(
      width: 350,
      child: MonthCalendar(
        month: month,
        firstMonth: firstMonth,
        lastMonth: lastMonth,
        onMonthChanged: onMonthChanged ?? (_) {},
        dayBuilder: (_, day) => Center(child: Text('${day.day}')),
      ),
    ),
  );

  testWidgets('lays the days out Sunday-first under the month title', (
    tester,
  ) async {
    // 1 Dec 2026 is a Tuesday: the third column.
    await pumpApp(tester, calendar(month: DateTime(2026, 12, 15)));

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('32'), findsNothing);
    final first = tester.getCenter(find.text('1'));
    final sixth = tester.getCenter(find.text('6')); // Sunday
    expect(sixth.dx, lessThan(first.dx));
    expect(sixth.dy, greaterThan(first.dy));
    expect(first.dx, closeTo(350 / 7 * 2.5, 1));
  });

  testWidgets('the arrows move a month and stop at the bounds', (tester) async {
    final changes = <DateTime>[];
    await pumpApp(
      tester,
      calendar(
        month: DateTime(2026, 12, 15),
        firstMonth: DateTime(2026, 12, 12),
        lastMonth: DateTime(2027, 2, 10),
        onMonthChanged: changes.add,
      ),
    );

    IconButton arrow(IconData icon) =>
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));
    expect(arrow(Icons.chevron_left).onPressed, isNull);

    await tester.tap(find.byIcon(Icons.chevron_right));
    expect(changes, [DateTime(2027, 1)]);

    await pumpApp(
      tester,
      calendar(
        month: DateTime(2027, 2),
        firstMonth: DateTime(2026, 12, 12),
        lastMonth: DateTime(2027, 2, 10),
      ),
    );
    expect(arrow(Icons.chevron_right).onPressed, isNull);
    expect(arrow(Icons.chevron_left).onPressed, isNotNull);
  });
}
