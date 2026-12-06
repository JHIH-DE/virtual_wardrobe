import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/buttons/filter_button.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';

import '../helpers/widget_harness.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    VoidCallback Function(BuildContext) run,
  ) {
    return pumpApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: run(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  Finder chipWithText(String text) =>
      find.byWidgetPredicate((w) => w is SelectableChip && w.label == text);

  void useNarrowSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  group('showChipGroupsSheet — filter (toggleAll) group', () {
    testWidgets('the "All" pill sits beside the title, above the options', (
      tester,
    ) async {
      var seasons = {'All'};
      await open(
        tester,
        (context) =>
            () => showChipGroupsSheet(
              context,
              groups: [
                FilterGroup.toggleAll(
                  label: 'Season',
                  options: const ['All', 'Summer', 'Winter'],
                  selected: () => seasons,
                  onChanged: (next) => seasons = next,
                ),
              ],
            ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(chipWithText('All'), findsOneWidget);
      expect(
        tester.getCenter(chipWithText('All')).dy,
        moreOrLessEquals(tester.getCenter(find.text('Season')).dy, epsilon: 1),
      );
      expect(
        tester.getTopLeft(chipWithText('All')).dx,
        greaterThan(tester.getTopRight(find.text('Season')).dx),
      );
      for (final option in ['Summer', 'Winter']) {
        expect(
          tester.getTopLeft(chipWithText(option)).dy,
          greaterThan(tester.getBottomLeft(chipWithText('All')).dy),
        );
      }
    });

    testWidgets('options keep their given order, left-aligned', (tester) async {
      useNarrowSurface(tester);
      var temps = {'All'};
      const opts = ['Cold', 'Chilly', 'Cool', 'Mild', 'Warm', 'Hot'];
      await open(
        tester,
        (context) =>
            () => showChipGroupsSheet(
              context,
              groups: [
                FilterGroup.toggleAll(
                  label: 'Temperature',
                  options: const ['All', ...opts],
                  selected: () => temps,
                  onChanged: (n) => temps = n,
                ),
              ],
            ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      Offset at(String l) => tester.getTopLeft(chipWithText(l));
      for (var i = 1; i < opts.length; i++) {
        final prev = at(opts[i - 1]);
        final cur = at(opts[i]);
        expect(
          cur.dy > prev.dy || (cur.dy == prev.dy && cur.dx > prev.dx),
          isTrue,
          reason: '${opts[i]} should follow ${opts[i - 1]}',
        );
      }
      expect(
        at('Cold').dx,
        moreOrLessEquals(tester.getTopLeft(find.text('Temperature')).dx),
      );
    });

    testWidgets('swatchOf gives option chips a colour dot; All has none', (
      tester,
    ) async {
      var colors = {'All'};
      await open(
        tester,
        (context) =>
            () => showChipGroupsSheet(
              context,
              groups: [
                FilterGroup.toggleAll(
                  label: 'Color',
                  options: const ['All', 'Navy', 'Mystery'],
                  selected: () => colors,
                  onChanged: (n) => colors = n,
                  swatchOf: (c) => c == 'Navy' ? const Color(0xFF1A237E) : null,
                ),
              ],
            ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      SelectableChip chip(String l) =>
          tester.widget<SelectableChip>(chipWithText(l));
      expect(chip('Navy').swatch, const Color(0xFF1A237E));
      expect(chip('Mystery').swatch, isNull);
      expect(chip('All').swatch, isNull);
    });

    testWidgets('tapping the "All" pill runs the same toggleWithAll logic', (
      tester,
    ) async {
      var seasons = {'All'};
      await open(
        tester,
        (context) =>
            () => showChipGroupsSheet(
              context,
              groups: [
                FilterGroup.toggleAll(
                  label: 'Season',
                  options: const ['All', 'Summer', 'Winter'],
                  selected: () => seasons,
                  onChanged: (next) => seasons = next,
                ),
              ],
            ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(chipWithText('Summer'));
      await tester.pumpAndSettle();
      expect(seasons, {'Summer'});

      await tester.tap(chipWithText('All'));
      await tester.pumpAndSettle();
      expect(seasons, {'All'});
    });
  });

  group('showChipGroupsSheet — plain multi-select group', () {
    testWidgets('no "All" pill and no button; taps toggle the caller\'s set '
        'directly, and the sheet completes once dismissed', (tester) async {
      final sel = <String>{'Spring'};
      var closed = false;

      await open(
        tester,
        (context) => () async {
          await showChipGroupsSheet(
            context,
            groups: [
              FilterGroup(
                label: 'Season',
                options: const ['Spring', 'Summer', 'Winter'],
                selected: () => sel,
                onToggle: (o) {
                  if (!sel.remove(o)) sel.add(o);
                },
              ),
            ],
          );
          closed = true;
        },
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(chipWithText('All'), findsNothing);
      expect(find.byType(ElevatedButton), findsOneWidget); // just 'open'

      await tester.tap(chipWithText('Summer'));
      await tester.pumpAndSettle();
      expect(sel, {'Spring', 'Summer'});
      expect(closed, isFalse);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    });
  });
}
