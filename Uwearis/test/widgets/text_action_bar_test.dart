import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  setUpAll(loadAppFont);

  Widget bar() => Scaffold(
    body: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TextActionBar(
        actions: [
          TextAction(icon: Icons.add, label: 'Add Photo', onPressed: () {}),
          TextAction(
            icon: Icons.auto_awesome_outlined,
            label: 'Generate Try-On',
            onPressed: () {},
          ),
        ],
      ),
    ),
  );

  testWidgets('the divider sits in the middle and each action is centred '
      'in its half', (tester) async {
    await pumpApp(tester, bar());
    final screen = tester.getSize(find.byType(Scaffold)).width;
    final divider = find.byWidgetPredicate(
      (w) => w is Container && w.constraints?.maxWidth == 1,
    );
    expect(
      tester.getCenter(divider).dx,
      moreOrLessEquals(screen / 2, epsilon: 1),
    );
    final buttons = find.byType(TextButton);
    final left = tester.getCenter(buttons.at(0)).dx;
    final right = tester.getCenter(buttons.at(1)).dx;
    expect(left + right, moreOrLessEquals(screen, epsilon: 1));
  });

  for (final c in layoutCases) {
    testWidgets('lays out at ${describeCase(c)}', (tester) async {
      applyLayoutCase(tester, c);
      await pumpApp(tester, bar());
      expect(tester.takeException(), isNull);
      for (final label in ['Add Photo', 'Generate Try-On']) {
        expect(isTruncated(tester, find.text(label)), isFalse);
        expectNoBrokenWords(tester, find.text(label));
      }
    });
  }
}
