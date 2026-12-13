import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/features/widgets/common/images/dashed_add_box.dart';
import 'package:uwearis/features/widgets/outfit/outfit_image.dart';
import 'package:uwearis/features/widgets/outfit/outfit_pin_calendar.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

DailyOutfitPin _pin(DateTime date, int outfitId, {int? groupId}) =>
    DailyOutfitPin(
      date: date,
      status: DailyPinStatus.applied,
      outfit: Outfit(id: outfitId, groupId: groupId ?? outfitId, imageUrl: ''),
    );

void main() {
  final today = DateTime(2026, 12, 12);

  Widget calendar({
    Map<DateTime, DailyOutfitPin>? pins,
    ValueChanged<DateTime>? onDayTap,
    ValueChanged<DateTime>? onAddTap,
    bool enabled = true,
  }) => Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: OutfitPinCalendar(
        month: today,
        onMonthChanged: (_) {},
        pins: pins,
        today: today,
        firstSelectable: today,
        lastSelectable: DateTime(2026, 12, 31),
        highlightOutfitId: 1,
        relatedGroupId: 1,
        onDayTap: onDayTap ?? (_) {},
        onAddTap: onAddTap,
        enabled: enabled,
      ),
    ),
  );

  Finder day(int d) => find.descendant(
    of: find.byType(OutfitPinCalendar),
    matching: find.text('$d'),
  );

  testWidgets('a pinned day shows its outfit; others show only the date', (
    tester,
  ) async {
    await pumpApp(
      tester,
      calendar(
        pins: {
          DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 1),
          DateTime(2026, 12, 20): _pin(DateTime(2026, 12, 20), 2),
        },
      ),
    );

    expect(find.byType(OutfitImage), findsNWidgets(2));
  });

  testWidgets('a past day shows a grey number and no outfit', (tester) async {
    await pumpApp(
      tester,
      calendar(
        pins: {
          DateTime(2026, 12, 10): _pin(DateTime(2026, 12, 10), 1),
          DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 2),
        },
      ),
    );

    expect(find.byType(OutfitImage), findsOneWidget);
    expect(tester.widget<Text>(day(10)).style?.color, AppColors.hintText);
    expect(tester.widget<Text>(day(15)).style?.color, AppColors.textPrimary);
  });

  testWidgets('today is white on a black circle', (tester) async {
    await pumpApp(tester, calendar(pins: const {}));

    expect(tester.widget<Text>(day(12)).style?.color, AppColors.textOnPrimary);
    final circle = tester.widget<Container>(
      find.ancestor(of: day(12), matching: find.byType(Container)).first,
    );
    expect((circle.decoration! as BoxDecoration).color, AppColors.textPrimary);
  });

  testWidgets('only the selectable days can be tapped', (tester) async {
    final tapped = <DateTime>[];
    await pumpApp(tester, calendar(pins: const {}, onDayTap: tapped.add));

    await tester.tap(day(11));
    await tester.tap(day(12));
    await tester.ensureVisible(day(31));
    await tester.pump();
    await tester.tap(day(31));

    expect(tapped, [DateTime(2026, 12, 12), DateTime(2026, 12, 31)]);
  });

  group('with a + for empty days', () {
    testWidgets('only empty selectable days get one, once pins are in', (
      tester,
    ) async {
      await pumpApp(tester, calendar(onAddTap: (_) {}));
      expect(find.byType(DashedAddBox), findsNothing);

      await pumpApp(
        tester,
        calendar(
          pins: {DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 2)},
          onAddTap: (_) {},
        ),
      );
      // 12–31, less the planned 15th.
      expect(find.byType(DashedAddBox), findsNWidgets(19));
    });

    testWidgets('the + and the outfit are tapped, never the date', (
      tester,
    ) async {
      final added = <DateTime>[];
      final opened = <DateTime>[];
      await pumpApp(
        tester,
        calendar(
          pins: {DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 2)},
          onDayTap: opened.add,
          onAddTap: added.add,
        ),
      );

      await tester.tap(day(12));
      await tester.tap(day(15));
      expect(added, isEmpty);
      expect(opened, isEmpty);

      await tester.tap(find.byType(DashedAddBox).first);
      await tester.ensureVisible(find.byType(OutfitImage));
      await tester.pump();
      await tester.tap(find.byType(OutfitImage));
      expect(added, [DateTime(2026, 12, 12)]);
      expect(opened, [DateTime(2026, 12, 15)]);
    });
  });

  testWidgets('while disabled, the + looks it and nothing responds', (
    tester,
  ) async {
    final taps = <DateTime>[];
    await pumpApp(
      tester,
      calendar(
        pins: {DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 2)},
        onDayTap: taps.add,
        onAddTap: taps.add,
        enabled: false,
      ),
    );

    expect(
      tester
          .widgetList<DashedAddBox>(find.byType(DashedAddBox))
          .every((box) => !box.enabled),
      isTrue,
    );
    await tester.tap(find.byType(DashedAddBox).first);
    await tester.tap(find.byType(OutfitImage));
    expect(taps, isEmpty);
  });

  group('layout', () {
    setUpAll(loadAppFont);

    for (final c in layoutCases) {
      testWidgets('stays readable · ${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c);
        await pumpApp(
          tester,
          calendar(
            pins: {DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 1)},
          ),
        );

        for (final d in [1, 15, 28, 31]) {
          expect(renderedLineCount(tester, day(d)), 1);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('marks its own days, and lightly another version\'s', (
    tester,
  ) async {
    await pumpApp(
      tester,
      calendar(
        pins: {
          DateTime(2026, 12, 15): _pin(DateTime(2026, 12, 15), 1),
          DateTime(2026, 12, 16): _pin(DateTime(2026, 12, 16), 5, groupId: 1),
          DateTime(2026, 12, 17): _pin(DateTime(2026, 12, 17), 9),
        },
      ),
    );

    Color? fillOf(int d) {
      final box = tester.widget<Container>(
        find.ancestor(of: day(d), matching: find.byType(Container)).first,
      );
      return (box.decoration as BoxDecoration?)?.color;
    }

    expect(fillOf(15), AppColors.accent);
    expect(fillOf(16), AppColors.accentTint);
    expect(fillOf(17), isNull);
  });
}
