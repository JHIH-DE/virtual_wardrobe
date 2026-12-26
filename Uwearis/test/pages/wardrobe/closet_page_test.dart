import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/closet_page.dart';
import 'package:uwearis/features/widgets/common/buttons/filter_button.dart';
import 'package:uwearis/features/widgets/garment/category_selector.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

Garment _garment(int id, GarmentCategory category) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
);

void main() {
  setUp(setUpFakeAuth);

  testWidgets(
    'an empty closet shows the "no garments" empty state, centered, with '
    'an Add Garment action that opens the add-clothing dialog',
    (tester) async {
      await pumpApp(
        tester,
        const ClosetPage(),
        overrides: [
          garmentsProvider.overrideWith(
            () => SeededGarmentsNotifier([], refreshReseeds: true),
          ),
        ],
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('No garments in Closet'), findsOneWidget);
      expect(
        find.text('Add pieces from this category to build out your closet.'),
        findsOneWidget,
      );
      expect(find.text('Add Garment'), findsOneWidget);

      expect(find.byType(CategorySelector), findsNothing);

      await tester.tap(find.text('Add Garment'));
      await tester.pumpAndSettle();

      expect(find.text('Add Clothing'), findsOneWidget);
    },
  );

  testWidgets('a non-empty closet still shows CategorySelector, so switching '
      'categories stays available', (tester) async {
    await pumpApp(
      tester,
      const ClosetPage(),
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier([
            _garment(1, GarmentCategory.top),
          ], refreshReseeds: true),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();

    expect(find.byType(CategorySelector), findsOneWidget);
  });

  testWidgets('hidden garments stay out until the eye button shows them, '
      'and the count follows', (tester) async {
    await pumpApp(
      tester,
      const ClosetPage(),
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier([
            _garment(1, GarmentCategory.top),
            _garment(2, GarmentCategory.top).copyWith(isHidden: true),
          ], refreshReseeds: true),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Item 1'), findsOneWidget);
    expect(find.text('Item 2'), findsNothing);
    expect(find.text('1'), findsOneWidget, reason: 'title count');

    await tester.tap(find.byType(FilterButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pump();
    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    expect(find.text('Item 2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Item 2')).dx,
      lessThan(tester.getTopLeft(find.text('Item 1')).dx),
      reason: 'hidden garments come first',
    );
    expect(find.text('2'), findsOneWidget, reason: 'title count');

    await tester.tap(find.byType(FilterButton));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value,
      isTrue,
      reason: 'the sheet reopens with the switch on',
    );
    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pump();
    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    expect(find.text('Item 2'), findsNothing);
  });

  testWidgets('a closet whose garments are all hidden says so and offers '
      'to show them', (tester) async {
    await pumpApp(
      tester,
      const ClosetPage(),
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier([
            _garment(1, GarmentCategory.top).copyWith(isHidden: true),
          ], refreshReseeds: true),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('All your garments are hidden'), findsOneWidget);
    expect(find.text('No garments in Closet'), findsNothing);

    await tester.tap(find.text('Show Hidden Items'));
    await tester.pump();
    expect(find.text('Item 1'), findsOneWidget);
  });
}
