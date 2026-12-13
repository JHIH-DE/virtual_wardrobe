import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

const _garment = Garment(
  id: 1,
  name: 'Bomber',
  category: GarmentCategory.outer,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  imageUrl: '',
);

Future<void> _pump(WidgetTester tester, Garment garment) => pumpApp(
  tester,
  Center(
    child: SizedBox(
      width: 180,
      child: GarmentCard(garment: garment, showSelectionIndicator: false),
    ),
  ),
);

void main() {
  setUpAll(loadAppFont);

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: name and color fit inside the card', (
      tester,
    ) async {
      applyLayoutCase(tester, c);
      await _pump(tester, _garment.copyWith(color: 'Navy'));

      final card = find.byType(GarmentCard);
      expectWithin(tester, find.text('Bomber'), card);
      expectWithin(tester, find.text('Navy'), card);
    });
  }

  testWidgets('a Not-yet garment shows the Not Owned tag top-left', (
    tester,
  ) async {
    await _pump(tester, _garment.copyWith(isOwned: false));

    final tag = find.text('Not Owned');
    expect(tag, findsOneWidget);
    final card = tester.getRect(find.byType(GarmentCard));
    final tagRect = tester.getRect(tag);
    expect(tagRect.left - card.left, lessThan(card.width / 2));
    expect(tagRect.top - card.top, lessThan(card.height / 2));
  });

  testWidgets('an owned, visible garment has no tag', (tester) async {
    await _pump(tester, _garment);
    expect(find.text('Not Owned'), findsNothing);
    expect(find.text('Hidden'), findsNothing);
  });

  testWidgets('a hidden garment shows the Hidden tag top-left', (tester) async {
    await _pump(tester, _garment.copyWith(isHidden: true));

    final card = tester.getRect(find.byType(GarmentCard));
    final tagRect = tester.getRect(find.text('Hidden'));
    expect(tagRect.left - card.left, lessThan(card.width / 2));
    expect(tagRect.top - card.top, lessThan(card.height / 2));
    expect(find.text('Not Owned'), findsNothing);
  });

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: Not Owned and Hidden both show, '
        'stacked, inside the card', (tester) async {
      applyLayoutCase(tester, c);
      await _pump(tester, _garment.copyWith(isOwned: false, isHidden: true));

      final zh = c.locale.languageCode == 'zh';
      final notOwned = find.text(zh ? '未擁有' : 'Not Owned');
      final hidden = find.text(zh ? '已隱藏' : 'Hidden');
      final card = find.byType(GarmentCard);
      expectWithin(tester, notOwned, card);
      expectWithin(tester, hidden, card);
      expect(
        tester.getRect(notOwned).bottom,
        lessThanOrEqualTo(tester.getRect(hidden).top),
      );
    });
  }
}
