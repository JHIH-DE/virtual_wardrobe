import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';
import 'package:uwearis/features/widgets/garment/garment_outfit_ideas_card.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  setUpAll(loadAppFont);

  Future<void> pumpCard(WidgetTester tester, {VoidCallback? onTryOn}) {
    return pumpApp(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: GarmentOutfitIdeasCard(
            title: 'Outfit 1',
            onTryOn: onTryOn,
            child: const Text('garments'),
          ),
        ),
      ),
    );
  }

  testWidgets('header — title and Try It On on the card surface, no '
      'divider — sits above the body', (tester) async {
    var taps = 0;
    await pumpCard(tester, onTryOn: () => taps++);

    final header = tester.widget<Container>(
      find
          .ancestor(of: find.text('Outfit 1'), matching: find.byType(Container))
          .first,
    );
    expect(header.color, isNull);
    expect(
      tester.getCenter(find.text('Try It On')).dy,
      tester.getCenter(find.text('Outfit 1')).dy,
    );

    expect(find.byType(Divider), findsNothing);
    expect(
      tester.getBottomLeft(find.text('Outfit 1')).dy,
      lessThan(tester.getTopLeft(find.text('garments')).dy),
    );

    await tester.tap(find.text('Try It On'));
    expect(taps, 1);
  });

  testWidgets('Try It On is an accent text action whose label sits _inset '
      'from the right edge', (tester) async {
    await pumpCard(tester, onTryOn: () {});
    expect(find.byType(TextActionButton), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Try It On')).style?.color,
      AppColors.accent,
    );
    final card = tester.getRect(find.byType(GarmentOutfitIdeasCard));
    expect(card.right - tester.getTopRight(find.text('Try It On')).dx, 14);
  });

  testWidgets('no onTryOn: no action, same header height', (tester) async {
    await pumpCard(tester, onTryOn: () {});
    final withAction = tester.getTopLeft(find.text('garments')).dy;

    await pumpCard(tester);

    expect(find.text('Try It On'), findsNothing);
    expect(tester.getTopLeft(find.text('garments')).dy, withAction);
  });

  for (final c in layoutCases) {
    testWidgets('title and Try It On stay readable at ${describeCase(c)}', (
      tester,
    ) async {
      applyLayoutCase(tester, c);
      await pumpApp(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: GarmentOutfitIdeasCard(
              title: 'Weekend Brunch Outfit',
              onTryOn: () {},
              child: const SizedBox(height: 40),
            ),
          ),
        ),
      );

      final card = find.byType(GarmentOutfitIdeasCard);
      final title = find.text('Weekend Brunch Outfit');
      final action = find.byType(TextActionButton);
      expectNoBrokenWords(tester, title);
      expect(isTruncated(tester, title), isFalse);
      expectWithin(tester, action, card);
      expect(tester.getRect(title).overlaps(tester.getRect(action)), isFalse);
    });
  }
}
