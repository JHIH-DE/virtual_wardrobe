import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_garment_picker_page.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_outfit_picker_page.dart';
import 'package:uwearis/features/widgets/common/buttons/bottom_action_button.dart';
import 'package:uwearis/features/widgets/garment/category_selector.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';
import 'package:uwearis/features/widgets/outfit/outfit_card.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

Garment _garment(int id, GarmentCategory category) => Garment(
  id: id,
  garmentId: id,
  name: 'Garment $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
);

Outfit _outfit(int id, {int? groupId}) => Outfit.fromJson({
  'outfit_id': id,
  'group_id': groupId ?? id * 10,
  'group_type': 'general',
  'status': 'completed',
  'garment_ids': [1, 3],
  'result_image_url': '',
  'season': <String>[],
  'style': <String>[],
});

final _closet = [
  _garment(1, GarmentCategory.top),
  _garment(2, GarmentCategory.top),
  _garment(3, GarmentCategory.socks),
  _garment(4, GarmentCategory.shoes),
];

final _groups = [
  for (final id in [5, 6, 7])
    OutfitGroup(groupId: id * 10, name: 'Look $id', versions: [_outfit(id)]),
];

void main() {
  setUpAll(loadAppFont);
  setUp(setUpFakeAuth);

  /// Opens [page]; the list gets one entry for each time it closed.
  Future<List<Object?>> open(
    WidgetTester tester,
    Widget page, {
    List<OutfitGroup>? groups,
  }) async {
    final results = <Object?>[];
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => results.add(
              await Navigator.push<Object?>(
                context,
                MaterialPageRoute(builder: (_) => page),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
      overrides: [
        garmentsProvider.overrideWith(() => SeededGarmentsNotifier(_closet)),
        outfitsProvider.overrideWith(
          () => SeededOutfitsNotifier.groups(groups ?? _groups),
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Finder done(int count) => find.text('Done ($count)');

  Future<void> tapCard(WidgetTester tester, Type card, int index) async {
    await tester.tap(find.byType(card).at(index));
    await tester.pumpAndSettle();
  }

  testWidgets("garments are picked across categories, in My Closet's order, "
      'and come back in the order picked', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    final results = await open(
      tester,
      const AssistantGarmentPickerPage(initial: {}, limit: 6),
    );
    final selector = tester.widget<CategorySelector>(
      find.byType(CategorySelector),
    );
    expect(selector.categories, [
      GarmentCategory.top,
      GarmentCategory.shoes,
      GarmentCategory.socks,
    ]);
    expect(find.textContaining('Done ('), findsNothing);

    await tapCard(tester, GarmentCard, 1);
    selector.onSelected(GarmentCategory.shoes);
    await tester.pumpAndSettle();
    await tapCard(tester, GarmentCard, 0);
    expect(done(2), findsOneWidget);

    // The second tap lands while the page is closing.
    await tester.tap(done(2));
    await tester.tap(done(2), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    expect((results.single! as List<Garment>).map((g) => g.id), [2, 4]);
  });

  testWidgets('what is attached starts checked, and going back changes '
      'nothing', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    final results = await open(
      tester,
      const AssistantGarmentPickerPage(initial: {1}, limit: 6),
    );
    expect(
      tester
          .widgetList<GarmentCard>(find.byType(GarmentCard))
          .map((c) => c.isSelected),
      [true, false],
    );
    await tapCard(tester, GarmentCard, 0);
    expect(done(0), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets('one past the limit is refused with a message', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    await open(tester, const AssistantGarmentPickerPage(initial: {}, limit: 1));
    await tapCard(tester, GarmentCard, 0);
    await tapCard(tester, GarmentCard, 1);
    expect(
      find.text("You've reached the attachment limit for one message."),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(done(1), findsOneWidget);
  });

  testWidgets('outfits come back with their names', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    final results = await open(
      tester,
      const AssistantOutfitPickerPage(initial: {5}, limit: 2),
    );
    await tapCard(tester, OutfitCard, 1);
    // Full: the third one is refused.
    await tapCard(tester, OutfitCard, 2);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(done(2));
    await tester.pumpAndSettle();
    expect(
      (results.single! as List<PickedOutfit>).map(
        (p) => (p.outfit.id, p.groupName),
      ),
      [(5, 'Look 5'), (6, 'Look 6')],
    );
  });

  testWidgets('a checked version stays on its card once the filter that '
      'showed it is cleared', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    // The attached version 6 isn't its outfit's cover, 5 is.
    final results = await open(
      tester,
      const AssistantOutfitPickerPage(initial: {6}, limit: 6),
      groups: [
        OutfitGroup(
          groupId: 50,
          coverOutfitId: 5,
          versions: [_outfit(5, groupId: 50), _outfit(6, groupId: 50)],
        ),
      ],
    );
    OutfitCard card() => tester.widget<OutfitCard>(find.byType(OutfitCard));
    expect((card().outfit.id, card().isSelected), (6, true));
    await tapCard(tester, OutfitCard, 0);
    expect((card().outfit.id, card().isSelected), (5, false));
    await tapCard(tester, OutfitCard, 0);
    await tester.tap(done(1));
    await tester.pumpAndSettle();
    expect((results.single! as List<PickedOutfit>).single.outfit.id, 5);
  });

  testWidgets('what is no longer listed is not counted, and Done drops it', (
    tester,
  ) async {
    applyLayoutCase(tester, layoutCases.first);
    final results = await open(
      tester,
      const AssistantGarmentPickerPage(initial: {1, 99}, limit: 2),
    );
    expect(done(1), findsOneWidget);
    // The gone one doesn't take a place either.
    await tapCard(tester, GarmentCard, 1);
    await tester.tap(done(2));
    await tester.pumpAndSettle();
    expect((results.single! as List<Garment>).map((g) => g.id), [1, 2]);
  });

  for (final c in layoutCases) {
    for (final (name, page, card) in <(String, Widget, Type)>[
      (
        'garments',
        const AssistantGarmentPickerPage(initial: {}, limit: 6),
        GarmentCard,
      ),
      (
        'outfits',
        const AssistantOutfitPickerPage(initial: {}, limit: 6),
        OutfitCard,
      ),
    ]) {
      testWidgets('$name picker: ${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c);
        await open(tester, page);
        await tapCard(tester, card, 0);
        expect(tester.takeException(), isNull);
        final button = find.byType(BottomActionButton);
        final l10n = AppLocalizations.of(tester.element(button));
        final label = find.text(l10n.assistantAttachDone(1));
        expectWithin(tester, label, button);
        expect(isTruncated(tester, label), isFalse);
      });
    }
  }
}
