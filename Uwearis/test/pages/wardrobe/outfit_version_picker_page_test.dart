import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_version_picker_page.dart';
import 'package:uwearis/features/widgets/common/carousel_dots_indicator.dart';
import 'package:uwearis/features/widgets/garment/garment_detail_dialog.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

Garment _garment(int id, String name, GarmentCategory category) => Garment(
  id: id,
  garmentId: id,
  name: name,
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
);

Map<String, dynamic> _outfitJson(int id, int groupId, List<int> garmentIds) => {
  'outfit_id': id,
  'group_id': groupId,
  'group_type': 'general',
  'status': 'completed',
  'garment_ids': garmentIds,
  'result_image_url': '',
  'season': <String>[],
  'style': <String>[],
  'is_favorite': false,
};

void main() {
  setUp(setUpFakeAuth);

  final closet = [
    _garment(1, 'Tee', GarmentCategory.top),
    _garment(2, 'Jeans', GarmentCategory.bottom),
    _garment(3, 'Sneakers', GarmentCategory.shoes),
    _garment(
      4,
      'Wishlist Coat',
      GarmentCategory.outer,
    ).copyWith(isOwned: false),
  ];

  /// Returns a getter for the popped result.
  Future<Outfit? Function()> pumpPage(
    WidgetTester tester,
    Outfit seed, {
    Set<int> packedGarmentIds = const {},
    Set<int> addedOutfitIds = const {},
    OutfitGroup? group,
    OutfitPickPurpose purpose = OutfitPickPurpose.trip,
  }) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    Outfit? popped;
    await pumpApp(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              popped = await Navigator.push<Outfit>(
                context,
                MaterialPageRoute(
                  builder: (_) => OutfitVersionPickerPage(
                    outfit: seed,
                    purpose: purpose,
                    group: group,
                    packedGarmentIds: packedGarmentIds,
                    addedOutfitIds: addedOutfitIds,
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier(closet, refreshReseeds: true),
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => popped;
  }

  testWidgets('a garment opens the same dialog as Outfit Details, with View '
      'Details', (tester) async {
    final client = MockClient((_) async => http.Response('', 500));
    await http.runWithClient(() async {
      await pumpPage(
        tester,
        Outfit(id: 72, groupId: 41, imageUrl: '', garmentIds: const [1]),
      );
      await tester.tap(find.text('Tee'));
      await tester.pumpAndSettle();

      expect(find.byType(GarmentDetailDialog), findsOneWidget);
      expect(find.text('View Details'), findsOneWidget);
    }, () => client);
  });

  group('planning a day', () {
    final client = MockClient((_) async => http.Response('', 500));

    testWidgets('pops with the version on screen', (tester) async {
      await http.runWithClient(() async {
        final popped = await pumpPage(
          tester,
          Outfit(id: 72, groupId: 41, imageUrl: '', garmentIds: const [1, 2]),
          purpose: OutfitPickPurpose.dailyPlan,
        );
        expect(find.text('Add to Trip'), findsNothing);

        await tester.tap(find.text('Plan for This Day'));
        await tester.pumpAndSettle();

        expect(popped()?.id, 72);
      }, () => client);
    });

    testWidgets('an unfinished version can\'t be planned, and says so', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await pumpPage(
          tester,
          Outfit(
            id: 72,
            groupId: 41,
            imageUrl: '',
            garmentIds: const [1],
            status: 'processing',
          ),
          purpose: OutfitPickPurpose.dailyPlan,
        );

        expect(find.text("This outfit can't be planned."), findsOneWidget);
        expect(find.text('Plan for This Day'), findsNothing);
      }, () => client);
    });

    for (final (label, garmentIds) in [
      ('one not owned', const [1, 4]),
      ('one deleted', const [1, 99]),
    ]) {
      testWidgets('an outfit with $label can\'t be planned', (tester) async {
        await http.runWithClient(() async {
          await pumpPage(
            tester,
            Outfit(id: 72, groupId: 41, imageUrl: '', garmentIds: garmentIds),
            purpose: OutfitPickPurpose.dailyPlan,
          );

          expect(
            find.text(
              'This outfit has an item that was deleted or that you don\'t '
              'own yet, so it can\'t be planned.',
            ),
            findsOneWidget,
          );
          expect(find.text('Plan for This Day'), findsNothing);
        }, () => client);
      });
    }
  });

  testWidgets('a group passed in shows every version at once, on the tapped '
      'one, even if the group fetch fails', (tester) async {
    Outfit version(int id) =>
        Outfit(id: id, groupId: 41, imageUrl: '', garmentIds: const [1]);
    // The group fetch fails, so whatever shows came from the group passed in.
    final client = MockClient((_) async => http.Response('', 500));
    await http.runWithClient(() async {
      await pumpPage(
        tester,
        version(72),
        group: OutfitGroup(
          groupId: 41,
          name: 'Layers',
          versions: [version(71), version(72), version(73)],
        ),
      );
      final dots = tester.widget<CarouselDotsIndicator>(
        find.byType(CarouselDotsIndicator),
      );
      expect(dots.count, 3);
      expect(dots.currentIndex, 1);
    }, () => client);
  });

  testWidgets(
    'swiping between versions moves the carousel dots and updates the garments, '
    'and Add to Trip pops with the version on screen',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/outfit/40')) {
          return jsonResponse(
            envelope({
              'group_id': 40,
              'name': 'Weekend Layers',
              'outfits': [
                _outfitJson(65, 40, [1]),
                // 99 isn't in the closet, so it can't be packed.
                _outfitJson(66, 40, [2, 3, 99]),
              ],
            }),
          );
        }
        return jsonResponse(envelope({}), status: 404);
      });

      await http.runWithClient(() async {
        final popped = await pumpPage(
          tester,
          Outfit(id: 65, groupId: 40, imageUrl: '', garmentIds: const [1]),
        );

        // The group's name is the toolbar title, not repeated in the body.
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text('Weekend Layers'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(ListView),
            matching: find.text('Weekend Layers'),
          ),
          findsNothing,
        );
        expect(
          tester.widget<CarouselDotsIndicator>(
            find.byType(CarouselDotsIndicator),
          ),
          isA<CarouselDotsIndicator>()
              .having((d) => d.count, 'count', 2)
              .having((d) => d.currentIndex, 'currentIndex', 0),
        );
        expect(find.text('Tee'), findsOneWidget);
        expect(find.text('Garments (1)'), findsOneWidget);

        await tester.drag(find.byType(PageView), const Offset(-800, 0));
        await tester.pumpAndSettle();

        expect(
          tester
              .widget<CarouselDotsIndicator>(find.byType(CarouselDotsIndicator))
              .currentIndex,
          1,
        );
        expect(find.text('Tee'), findsNothing);
        expect(find.text('Jeans'), findsOneWidget);
        expect(find.text('Sneakers'), findsOneWidget);
        expect(find.text('Garments (2)'), findsOneWidget);

        await tester.tap(find.text('Add to Trip'));
        await tester.pumpAndSettle();

        expect(find.byType(OutfitVersionPickerPage), findsNothing);
        expect(popped()?.id, 66);
      }, () => client);
    },
  );

  testWidgets(
    'a version whose garments are all packed can still be added (with a '
    'note); only a version already in the trip hides Add to Trip',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/outfit/40')) {
          return jsonResponse(
            envelope({
              'group_id': 40,
              'outfits': [
                _outfitJson(65, 40, [1, 2]),
                _outfitJson(66, 40, [2, 3]),
              ],
            }),
          );
        }
        return jsonResponse(envelope({}), status: 404);
      });

      await http.runWithClient(() async {
        final popped = await pumpPage(
          tester,
          Outfit(id: 65, groupId: 40, imageUrl: '', garmentIds: const [1, 2]),
          packedGarmentIds: {1, 2},
          addedOutfitIds: {66},
        );

        expect(
          find.text(
            'All garments in this version are already in your Suitcase.',
          ),
          findsOneWidget,
        );
        expect(find.text('Add to Trip'), findsOneWidget);

        await tester.drag(find.byType(PageView), const Offset(-800, 0));
        await tester.pumpAndSettle();

        expect(find.text('Already added to this trip'), findsOneWidget);
        expect(find.text('Add to Trip'), findsNothing);

        await tester.drag(find.byType(PageView), const Offset(800, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to Trip'));
        await tester.pumpAndSettle();
        expect(popped()?.id, 65);
      }, () => client);
    },
  );

  testWidgets('if the versions fail to load, the tapped outfit is still '
      'offered on its own, without carousel dots', (tester) async {
    final client = MockClient(
      (request) async => jsonResponse(envelope({}), status: 500),
    );

    await http.runWithClient(() async {
      final popped = await pumpPage(
        tester,
        Outfit(id: 70, groupId: 41, imageUrl: '', garmentIds: const [3]),
      );

      expect(find.byType(CarouselDotsIndicator), findsNothing);
      expect(find.text('Sneakers'), findsOneWidget);

      await tester.tap(find.text('Add to Trip'));
      await tester.pumpAndSettle();

      expect(popped()?.id, 70);
    }, () => client);
  });

  testWidgets('a version with a not-yet-owned garment can\'t be added', (
    tester,
  ) async {
    final client = MockClient(
      (request) async => jsonResponse(envelope({}), status: 500),
    );

    await http.runWithClient(() async {
      await pumpPage(
        tester,
        Outfit(id: 71, groupId: 42, imageUrl: '', garmentIds: const [1, 2, 4]),
      );

      expect(find.text('Wishlist Coat'), findsOneWidget);
      expect(
        find.text(
          "This outfit includes items you don't own yet, so it can't be "
          'added to a trip.',
        ),
        findsOneWidget,
      );
      expect(find.text('Add to Trip'), findsNothing);
    }, () => client);
  });
}
