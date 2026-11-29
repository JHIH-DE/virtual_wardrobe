import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/home_getting_started_view.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  testWidgets(
    'the whole checklist (About You, My Virtual Model, Top, Bottom, Shoes, '
    'Create Outfit) is always visible in one card, with only the done rows '
    'checked, and the CTA still reads Get Started before About You is done',
    (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: false,
            hasVirtualModel: true,
            hasTop: false,
            hasBottom: false,
            hasShoes: false,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () {},
            onCreateOutfit: () {},
          ),
        ),
      );

      expect(find.text('Your first outfit\nstarts here'), findsOneWidget);
      expect(find.text('Tell Us About You'), findsOneWidget);
      expect(find.text('Add Virtual Model'), findsOneWidget);
      expect(find.text('Top'), findsOneWidget);
      expect(find.text('Bottom'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);
      expect(find.text('Add Garments'), findsOneWidget);
      expect(find.text('0/3 added'), findsOneWidget);
      // My Virtual Model (both photos already set) is the only done row.
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(6));
      // The first row isn't done, so the CTA is still "Get Started".
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.text('Next'), findsNothing);
      expect(find.text('Up next: Tell Us About You'), findsOneWidget);
    },
  );

  testWidgets('once About You is done the CTA switches to Next, even though My '
      'Virtual Model is still pending, and tapping it skips straight to My '
      'Virtual Model', (tester) async {
    var opened = false;
    await pumpApp(
      tester,
      Scaffold(
        body: HomeGettingStartedView(
          hasAboutYou: true,
          hasVirtualModel: false,
          hasTop: false,
          hasBottom: false,
          hasShoes: false,
          hasCreatedOutfit: false,
          onGetStarted: () => fail('About You is already done'),
          onSetUpVirtualModel: () => opened = true,
          onAddClothing: () {},
          onCreateOutfit: () {},
        ),
      ),
    );

    // About You done; everything else (including Create Outfit) pending.
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(6));
    expect(find.text('Get Started'), findsNothing);
    expect(find.text('Next'), findsOneWidget);

    // About You is done, so "Next" goes to the first unchecked step.
    await tester.tap(find.text('Next'));
    expect(opened, isTrue);
  });

  testWidgets(
    'no generated virtual model keeps My Virtual Model pending, while the '
    'CTA stays Next since About You is already done',
    (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: false,
            hasTop: false,
            hasBottom: false,
            hasShoes: false,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () {},
            onCreateOutfit: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(6));
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets(
    'profile done but a closet missing Shoes keeps the CTA reading Next '
    '(About You already done), which still opens the existing add-clothing '
    'flow, with Top/Bottom already checked',
    (tester) async {
      var addClothingTapped = false;
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: true,
            hasTop: true,
            hasBottom: true,
            hasShoes: false,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () => addClothingTapped = true,
            onCreateOutfit: () {},
          ),
        ),
      );

      // About You, My Virtual Model, Top, Bottom done; Shoes and Create
      // Outfit still pending.
      expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(3));
      expect(find.text('Get Started'), findsNothing);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('Up next: Add Garments'), findsOneWidget);

      await tester.tap(find.text('Next'));
      expect(addClothingTapped, isTrue);
    },
  );

  testWidgets(
    'profile done and an empty closet leaves Top/Bottom/Shoes and Create '
    'Outfit all pending, with the CTA reading Next',
    (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: true,
            hasTop: false,
            hasBottom: false,
            hasShoes: false,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () {},
            onCreateOutfit: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(5));
      expect(find.text('Next'), findsOneWidget);
    },
  );

  testWidgets(
    'profile and a full Top/Bottom/Shoes closet done still reads Next on '
    'the CTA, which now opens the existing add-outfit flow',
    (tester) async {
      var createOutfitTapped = false;
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: true,
            hasTop: true,
            hasBottom: true,
            hasShoes: true,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () {},
            onCreateOutfit: () => createOutfitTapped = true,
          ),
        ),
      );

      // A finished closet still shows its tiles, all checked.
      expect(find.byIcon(Icons.check_circle), findsNWidgets(6));
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(find.text('3/3 added'), findsOneWidget);
      expect(find.text('Top'), findsOneWidget);
      // "Create Outfit" is the row label; the CTA reads "Next".
      expect(find.text('Create Outfit'), findsOneWidget);
      expect(find.text('Up next: Create Outfit'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      await tester.tap(find.text('Next'));
      expect(createOutfitTapped, isTrue);
    },
  );

  testWidgets(
    'an established user with outfits but an incomplete closet sees Create '
    'Outfit checked',
    (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: true,
            hasTop: true,
            hasBottom: true,
            hasShoes: false,
            hasCreatedOutfit: true,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () {},
            onCreateOutfit: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.check_circle), findsNWidgets(5));
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(2));
    },
  );

  testWidgets(
    'Add Garments shows its progress and tiles with no collapse control, '
    'and tapping a pending tile opens the add-clothing flow',
    (tester) async {
      var addTapped = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: HomeGettingStartedView(
            hasAboutYou: true,
            hasVirtualModel: true,
            hasTop: true,
            hasBottom: false,
            hasShoes: false,
            hasCreatedOutfit: false,
            onGetStarted: () {},
            onSetUpVirtualModel: () {},
            onAddClothing: () => addTapped++,
            onCreateOutfit: () {},
          ),
        ),
      );

      expect(find.text('1/3 added'), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);

      // A done tile doesn't reopen the flow; a pending one does.
      await tester.tap(find.text('Top'));
      expect(addTapped, 0);
      await tester.tap(find.text('Shoes'));
      expect(addTapped, 1);

      // The header isn't a toggle.
      await tester.tap(find.text('Add Garments'));
      await tester.pump();
      expect(find.text('Shoes'), findsOneWidget);
    },
  );

  for (final c in layoutCases) {
    testWidgets('Add Garments lays out readably · ${describeCase(c)}', (
      tester,
    ) async {
      await loadAppFont();
      applyLayoutCase(tester, c, height: 2400);
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: HomeGettingStartedView(
              hasAboutYou: true,
              hasVirtualModel: true,
              hasTop: true,
              hasBottom: false,
              hasShoes: false,
              hasCreatedOutfit: false,
              onGetStarted: () {},
              onSetUpVirtualModel: () {},
              onAddClothing: () {},
              onCreateOutfit: () {},
            ),
          ),
        ),
      );
      final en = c.locale.languageCode == 'en';
      for (final label
          in en
              ? ['Add Garments', 'Top', 'Bottom', 'Shoes', '1/3 added']
              : ['新增衣物', '上衣', '下身', '鞋子', '已新增 1/3']) {
        final text = find.text(label);
        expect(text, findsOneWidget, reason: label);
        expect(isTruncated(tester, text), isFalse, reason: label);
        expectNoBrokenWords(tester, text);
      }
    });
  }
}
