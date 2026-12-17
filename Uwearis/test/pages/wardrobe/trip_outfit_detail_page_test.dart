import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/data/trip_outfit.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/trip_outfit_detail_page.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';
import 'package:uwearis/features/widgets/common/labeled_divider.dart';
import 'package:uwearis/features/widgets/common/overlays/error_state_widget.dart';
import 'package:uwearis/features/widgets/garment/garment_detail_dialog.dart';
import 'package:uwearis/features/widgets/garment/garment_list_card.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/widget_harness.dart';

Map<String, dynamic> _collectionJson(List<Map<String, dynamic>> outfits) => {
  'trip_id': 7,
  'total_days': 4,
  'suggested_outfit_count': {'min': 4, 'max': 6},
  'suitcase_items': [
    {'garment_id': 1, 'name': 'Item 1', 'category': 'top'},
  ],
  'outfits': outfits,
  'refresh_batch_size': 0,
  'ai_added_count': 0,
  'ai_status': 'no_new',
};

Map<String, dynamic> _outfitJson(int id, String name) => {
  'id': id,
  'source': 'suggested',
  'name': name,
  'is_replaceable': false,
  'garments': [
    {'garment_id': 1, 'name': 'Item 1', 'category': 'top'},
  ],
};

void main() {
  setUp(setUpFakeAuth);

  testWidgets(
    'missing garments: the notice sits above the garments divider with '
    'Edit beside it and Add to Suitcase the only pill',
    (tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final outfit = _outfitJson(1, 'Airport Layers')
        ..['garments'] = [
          {'garment_id': 1, 'name': 'Item 1', 'category': 'top'},
          {'garment_id': 2, 'name': 'Item 2', 'category': 'bottom'},
        ];
      await pumpApp(
        tester,
        const TripOutfitDetailPage(tripId: 7, tripOutfitId: 1),
        overrides: [
          tripDetailProvider.overrideWithBuild(
            (_, _) => TripOutfitCollection.fromJson(_collectionJson([outfit])),
          ),
        ],
      );
      await tester.pumpAndSettle();

      final l10n = AppLocalizationsEn();
      final count = tester.getRect(find.text(l10n.missingGarmentsCount(1)));
      final edit = find.widgetWithText(TextActionButton, l10n.edit);
      expect(edit, findsOneWidget);
      final editRect = tester.getRect(edit);
      expect(editRect.left, greaterThan(count.right));
      final pack = tester.getRect(
        find.widgetWithText(PillButton, l10n.addToSuitcase),
      );
      expect(
        editRect.center.dy,
        moreOrLessEquals((count.top + pack.bottom) / 2, epsilon: 1),
      );
      final divider = tester.getRect(find.byType(LabeledDivider));
      expect(count.bottom, lessThan(divider.top));
      expect(find.text(l10n.editOutfitTitle), findsNothing);
      expect(
        find.widgetWithText(PillButton, l10n.addToSuitcase),
        findsOneWidget,
      );
    },
  );

  testWidgets('a garment opens the same dialog as Outfit Details, with View '
      'Details', (tester) async {
    await pumpApp(
      tester,
      const TripOutfitDetailPage(tripId: 7, tripOutfitId: 1),
      overrides: [
        tripDetailProvider.overrideWithBuild(
          (_, _) => TripOutfitCollection.fromJson(
            _collectionJson([_outfitJson(1, 'Airport Layers')]),
          ),
        ),
      ],
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(GarmentListCard));
    await tester.tap(find.byType(GarmentListCard));
    await tester.pumpAndSettle();

    expect(find.byType(GarmentDetailDialog), findsOneWidget);
    expect(find.text(AppLocalizationsEn().viewDetails), findsOneWidget);
  });

  testWidgets('View Details opens the closet garment, not the trip copy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/garments/1')) {
        return jsonResponse(
          envelope({
            'id': 1,
            'name': 'Item 1',
            'category': 'top',
            'sub_category': 't_shirt',
            'brand': 'Uniqlo',
          }),
        );
      }
      return jsonResponse(envelope(<String, dynamic>{}));
    });
    await http.runWithClient(() async {
      await pumpApp(
        tester,
        const TripOutfitDetailPage(tripId: 7, tripOutfitId: 1),
        overrides: [
          tripDetailProvider.overrideWithBuild(
            (_, _) => TripOutfitCollection.fromJson(
              _collectionJson([_outfitJson(1, 'Airport Layers')]),
            ),
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(GarmentListCard));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizationsEn().viewDetails));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final page = tester.widget<GarmentDetailsPage>(
        find.byType(GarmentDetailsPage),
      );
      expect(page.initialGarment.brand, 'Uniqlo');
      expect(page.initialGarment.subCategory, 't_shirt');
    }, () => client);
  });

  testWidgets('a trip that fails to load shows an error, not an empty pop', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const TripOutfitDetailPage(tripId: 7, tripOutfitId: 2),
      overrides: [
        tripDetailProvider.overrideWithBuild(
          (_, _) => throw const ApiException(statusCode: 400, message: 'bad'),
        ),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.byType(ErrorStateWidget), findsOneWidget);
    expect(find.byType(TripOutfitDetailPage), findsOneWidget);
  });

  testWidgets(
    'a cached trip without the outfit is re-read before counting it gone',
    (tester) async {
      var reads = 0;
      await http.runWithClient(
        () async {
          await pumpApp(
            tester,
            const TripOutfitDetailPage(
              tripId: 7,
              tripOutfitId: 2,
              reloadIfMissing: true,
            ),
            overrides: [
              tripDetailProvider.overrideWithBuild(
                (_, _) => TripOutfitCollection.fromJson(
                  _collectionJson([_outfitJson(1, 'Airport Layers')]),
                ),
              ),
            ],
          );
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          reads++;
          return jsonResponse(
            envelope(
              _collectionJson([
                _outfitJson(1, 'Airport Layers'),
                _outfitJson(2, 'Museum Day'),
              ]),
            ),
          );
        }),
      );
      expect(reads, 1);
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Museum Day'),
        ),
        findsOneWidget,
      );
    },
  );

  Widget launcher(TripOutfitDetailPage page) => Builder(
    builder: (context) => TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => page),
      ),
      child: const Text('open'),
    ),
  );

  testWidgets('an outfit missing from the collection pops without a re-read', (
    tester,
  ) async {
    var reads = 0;
    await http.runWithClient(
      () async {
        await pumpApp(
          tester,
          launcher(const TripOutfitDetailPage(tripId: 7, tripOutfitId: 2)),
          overrides: [
            tripDetailProvider.overrideWithBuild(
              (_, _) => TripOutfitCollection.fromJson(
                _collectionJson([_outfitJson(1, 'Airport Layers')]),
              ),
            ),
          ],
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async {
        reads++;
        return jsonResponse(envelope(_collectionJson(const [])));
      }),
    );
    expect(reads, 0);
    expect(find.byType(TripOutfitDetailPage), findsNothing);
    expect(
      find.text(AppLocalizationsEn().tripOutfitNoLongerInTrip),
      findsNothing,
    );
  });

  testWidgets('an outfit still missing after the re-read pops with a message', (
    tester,
  ) async {
    final announced = <int>[];
    final sub = TripDetailNotifier.collectionChanges.listen(announced.add);
    addTearDown(sub.cancel);
    var reads = 0;
    await http.runWithClient(
      () async {
        await pumpApp(
          tester,
          launcher(
            const TripOutfitDetailPage(
              tripId: 7,
              tripOutfitId: 2,
              reloadIfMissing: true,
            ),
          ),
          overrides: [
            tripDetailProvider.overrideWithBuild(
              (_, _) => TripOutfitCollection.fromJson(
                _collectionJson([_outfitJson(1, 'Airport Layers')]),
              ),
            ),
          ],
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      },
      () => MockClient((request) async {
        reads++;
        return jsonResponse(
          envelope(_collectionJson([_outfitJson(1, 'Airport Layers')])),
        );
      }),
    );
    expect(reads, 1);
    expect(find.byType(TripOutfitDetailPage), findsNothing);
    expect(
      find.text(AppLocalizationsEn().tripOutfitNoLongerInTrip),
      findsOneWidget,
    );
    expect(announced, [7], reason: "Today's plan re-reads");
    // Let the snack bar's timer run out.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('a deleted trip pops with a message instead of a dead retry', (
    tester,
  ) async {
    final announced = <int>[];
    final sub = TripDetailNotifier.collectionChanges.listen(announced.add);
    addTearDown(sub.cancel);
    await pumpApp(
      tester,
      launcher(const TripOutfitDetailPage(tripId: 7, tripOutfitId: 2)),
      overrides: [
        tripDetailProvider.overrideWithBuild(
          (_, _) => throw const ApiException(
            statusCode: 404,
            errorCode: 'TRIP_NOT_FOUND',
            message: 'gone',
          ),
        ),
      ],
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(TripOutfitDetailPage), findsNothing);
    expect(find.byType(ErrorStateWidget), findsNothing);
    expect(find.text(AppLocalizationsEn().tripNoLongerExists), findsOneWidget);
    expect(announced, [7], reason: "Today's plan re-reads");
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
