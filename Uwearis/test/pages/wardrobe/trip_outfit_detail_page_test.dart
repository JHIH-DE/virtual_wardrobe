import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/data/trip_outfit.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/trip_outfit_detail_page.dart';
import 'package:uwearis/features/widgets/common/app_popup_menu.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';
import 'package:uwearis/features/widgets/common/labeled_divider.dart';
import 'package:uwearis/features/widgets/common/overlays/error_state_widget.dart';
import 'package:uwearis/features/widgets/garment/garment_detail_dialog.dart';
import 'package:uwearis/features/widgets/garment/garment_list_card.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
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

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byWidgetPredicate((w) => w is AppPopupMenu));
  await tester.pumpAndSettle();
}

void main() {
  setUp(setUpFakeAuth);

  group('Save to My Outfits', () {
    setUp(OutfitService().clearPendingTripCopyKeys);

    /// [pushed] opens the page from a launcher, so it can pop.
    Future<void> pumpOutfit(
      WidgetTester tester,
      Map<String, dynamic> outfit, {
      bool pushed = false,
    }) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const page = TripOutfitDetailPage(tripId: 7, tripOutfitId: 1);
      await pumpApp(
        tester,
        pushed
            ? Builder(
                builder: (context) => TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => page),
                  ),
                  child: const Text('open'),
                ),
              )
            : page,
        overrides: [
          tripDetailProvider.overrideWithBuild(
            (_, _) => TripOutfitCollection.fromJson(_collectionJson([outfit])),
          ),
          outfitsProvider.overrideWith(
            () => SeededOutfitsNotifier.groups(const [], refreshReseeds: true),
          ),
        ],
      );
      await tester.pumpAndSettle();
      if (pushed) {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      }
    }

    /// Menu → Save to My Outfits → ＋ → confirm, typing [name] first.
    Future<void> copyToNewGroup(WidgetTester tester, {String? name}) async {
      final l10n = AppLocalizationsEn();
      await _openMenu(tester);
      await tester.tap(find.text(l10n.copyToMyOutfits));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.addOutfitGroup));
      await tester.pumpAndSettle();
      if (name != null) {
        await tester.enterText(find.byType(TextField), name);
        await tester.pump();
      }
      await tester.tap(find.text(l10n.copyTripOutfitConfirm));
      await tester.pumpAndSettle();
    }

    http.Response copyRefused(String code, {int status = 404}) => jsonResponse({
      'success': false,
      'message': 'refused',
      'data': null,
      'error_code': code,
    }, status: status);

    testWidgets('an unnamed outfit suggests no name', (tester) async {
      final l10n = AppLocalizationsEn();
      await pumpOutfit(tester, _outfitJson(1, 'x')..['name'] = null);
      await _openMenu(tester);
      await tester.tap(find.text(l10n.copyToMyOutfits));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.addOutfitGroup));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });

    testWidgets('after an unknown outcome, a reopened page resends the same '
        'key', (tester) async {
      final l10n = AppLocalizationsEn();
      final keys = <String?>[];
      final client = MockClient((request) async {
        if (!request.url.path.endsWith('/copy-to-outfits')) {
          return jsonResponse(envelope(const <Object>[]));
        }
        keys.add(request.headers['Idempotency-Key']);
        throw http.ClientException('connection closed');
      });
      await http.runWithClient(() async {
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await copyToNewGroup(tester);
        expect(find.text(l10n.tripOutfitCopyOutcomeUnknown), findsOneWidget);

        // A fresh page, as after going back and reopening the outfit.
        await tester.pumpWidget(const SizedBox());
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await copyToNewGroup(tester);
      }, () => client);

      expect(keys, hasLength(2));
      expect(keys.first, isNotNull);
      expect(keys.last, keys.first);
    });

    testWidgets('an outfit removed elsewhere leaves even when the re-read '
        'fails', (tester) async {
      var reads = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/copy-to-outfits')) {
          return copyRefused('TRIP_OUTFIT_NOT_FOUND');
        }
        if (request.url.path.endsWith('/trip_plans/7/outfits')) {
          reads++;
          return jsonResponse({'success': false}, status: 503);
        }
        return jsonResponse(envelope(const <Object>[]));
      });
      await http.runWithClient(() async {
        await pumpOutfit(
          tester,
          _outfitJson(1, 'Airport Layers'),
          pushed: true,
        );
        await copyToNewGroup(tester);
      }, () => client);

      expect(reads, 1);
      expect(find.byType(TripOutfitDetailPage), findsNothing);
      expect(
        find.text(AppLocalizationsEn().tripOutfitNoLongerInTrip),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('an outfit that changed mid-copy is re-read and the page '
        'stays', (tester) async {
      final l10n = AppLocalizationsEn();
      var reads = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/copy-to-outfits')) {
          return copyRefused('TRIP_OUTFIT_CHANGED_DURING_COPY', status: 409);
        }
        if (request.url.path.endsWith('/trip_plans/7/outfits')) {
          reads++;
          return jsonResponse(
            envelope(_collectionJson([_outfitJson(1, 'Airport Layers')])),
          );
        }
        return jsonResponse(envelope(const <Object>[]));
      });
      await http.runWithClient(() async {
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await copyToNewGroup(tester);
      }, () => client);

      expect(reads, 1);
      expect(find.text(l10n.tripOutfitChangedDuringCopy), findsOneWidget);
      expect(find.byType(TripOutfitDetailPage), findsOneWidget);
    });

    testWidgets('a catch-all 500 is an unknown outcome and keeps the key', (
      tester,
    ) async {
      final l10n = AppLocalizationsEn();
      final keys = <String?>[];
      final client = MockClient((request) async {
        if (!request.url.path.endsWith('/copy-to-outfits')) {
          return jsonResponse(envelope(const <Object>[]));
        }
        keys.add(request.headers['Idempotency-Key']);
        return jsonResponse({
          'success': false,
          'message': 'boom',
          'data': null,
          'error_code': 'INTERNAL_SERVER_ERROR',
        }, status: 500);
      });
      await http.runWithClient(() async {
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await copyToNewGroup(tester);
        expect(find.text(l10n.tripOutfitCopyOutcomeUnknown), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();
        await copyToNewGroup(tester);
      }, () => client);

      expect(keys, hasLength(2));
      expect(keys.last, keys.first);
    });

    testWidgets('a deleted trip leaves with a message', (tester) async {
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/copy-to-outfits')) {
          return copyRefused('TRIP_NOT_FOUND');
        }
        return jsonResponse(envelope(const <Object>[]));
      });
      await http.runWithClient(() async {
        await pumpOutfit(
          tester,
          _outfitJson(1, 'Airport Layers'),
          pushed: true,
        );
        await copyToNewGroup(tester);
      }, () => client);

      expect(find.byType(TripOutfitDetailPage), findsNothing);
      expect(
        find.text(AppLocalizationsEn().tripNoLongerExists),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    });

    testWidgets('a replay that comes back in another group renames nothing', (
      tester,
    ) async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        if (request.method == 'PATCH') {
          requests.add(request);
          return jsonResponse(envelope(<String, dynamic>{}));
        }
        if (!request.url.path.endsWith('/copy-to-outfits')) {
          return jsonResponse(envelope(const <Object>[]));
        }
        requests.add(request);
        // The earlier copy (11), since moved into the user's "Work".
        return jsonResponse(
          envelope({
            'group_id': 701,
            'type': 'general',
            'name': 'Work',
            'outfits': [
              for (final id in [4, 11])
                {
                  'outfit_id': id,
                  'group_id': 701,
                  'status': 'completed',
                  'garment_ids': [1],
                },
            ],
            'created_outfit_id': 11,
          }),
          status: 201,
        );
      });
      await http.runWithClient(() async {
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await copyToNewGroup(tester, name: 'Summer');
      }, () => client);

      expect(requests.map((r) => r.method), ['POST']);
      expect(
        find.text(AppLocalizationsEn().tripOutfitCopiedTo('Work')),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('is offered for a saved outfit the trip tried on itself', (
      tester,
    ) async {
      final rendered = _outfitJson(1, 'Office')
        ..['source'] = 'saved_outfit'
        ..['source_outfit_id'] = 40
        ..['outfit_id'] = 90;
      await pumpOutfit(tester, rendered);
      await _openMenu(tester);
      expect(find.text(AppLocalizationsEn().copyToMyOutfits), findsOneWidget);
    });

    testWidgets('is offered for a suggested outfit', (tester) async {
      await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
      await _openMenu(tester);
      expect(find.text(AppLocalizationsEn().copyToMyOutfits), findsOneWidget);
    });

    testWidgets('is hidden for an unedited saved outfit', (tester) async {
      final saved = _outfitJson(1, 'Office')
        ..['source'] = 'saved_outfit'
        ..['source_outfit_id'] = 40;
      await pumpOutfit(tester, saved);
      await _openMenu(tester);
      expect(find.text(AppLocalizationsEn().copyToMyOutfits), findsNothing);
    });

    testWidgets('an edited saved outfit can be copied', (tester) async {
      final edited = _outfitJson(1, 'Office')
        ..['source'] = 'saved_outfit'
        ..['source_outfit_id'] = 40
        ..['is_manually_edited'] = true;
      await pumpOutfit(tester, edited);
      await _openMenu(tester);
      expect(find.text(AppLocalizationsEn().copyToMyOutfits), findsOneWidget);
    });

    /// Copies into a new outfit, confirming the name dialog after
    /// [typedName] (if given) replaces the suggested name.
    Future<List<http.Request>> copyToNewOutfit(
      WidgetTester tester, {
      String? typedName,
    }) async {
      final l10n = AppLocalizationsEn();
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        if (request.method == 'PATCH') {
          requests.add(request);
          return jsonResponse(envelope(<String, dynamic>{}));
        }
        if (!request.url.path.endsWith('/copy-to-outfits')) {
          return jsonResponse(envelope(const <Object>[]));
        }
        requests.add(request);
        return jsonResponse(
          envelope({
            'group_id': 705,
            'type': 'general',
            'name': 'Airport Layers',
            'outfits': [
              {
                'outfit_id': 11,
                'group_id': 705,
                'status': 'completed',
                'garment_ids': [1],
              },
            ],
            'created_outfit_id': 11,
          }),
          status: 201,
        );
      });
      await http.runWithClient(() async {
        await pumpOutfit(tester, _outfitJson(1, 'Airport Layers'));
        await _openMenu(tester);
        await tester.tap(find.text(l10n.copyToMyOutfits));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(l10n.addOutfitGroup));
        await tester.pumpAndSettle();
        // The trip outfit's name is suggested.
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          'Airport Layers',
        );
        if (typedName != null) {
          await tester.enterText(find.byType(TextField), typedName);
          await tester.pump();
        }
        await tester.tap(find.text(l10n.copyTripOutfitConfirm));
        await tester.pumpAndSettle();
      }, () => client);
      return requests;
    }

    testWidgets('the suggested name copies once and lists it in My Outfits', (
      tester,
    ) async {
      final l10n = AppLocalizationsEn();
      final requests = await copyToNewOutfit(tester);

      final post = requests.single;
      expect(
        post.url.path,
        endsWith('/trip_plans/7/outfits/1/copy-to-outfits'),
      );
      expect(post.headers['Idempotency-Key'], isNotEmpty);
      expect(
        find.text(l10n.tripOutfitCopiedTo('Airport Layers')),
        findsOneWidget,
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TripOutfitDetailPage)),
      );
      expect(container.read(outfitsProvider).value!.map((g) => g.groupId), [
        705,
      ]);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('a changed name is set on the new outfit after the copy', (
      tester,
    ) async {
      final l10n = AppLocalizationsEn();
      final requests = await copyToNewOutfit(tester, typedName: 'Kyoto Day');

      expect(requests.map((r) => r.method), ['POST', 'PATCH']);
      expect(requests.last.url.path, endsWith('/outfit/705'));
      expect(jsonDecode(requests.last.body), {'name': 'Kyoto Day'});
      expect(find.text(l10n.tripOutfitCopiedTo('Kyoto Day')), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(TripOutfitDetailPage)),
      );
      expect(container.read(outfitsProvider).value!.single.name, 'Kyoto Day');
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('deleted garments are refused before anything is sent', (
      tester,
    ) async {
      final l10n = AppLocalizationsEn();
      final outfit = _outfitJson(1, 'Airport Layers')
        ..['garments'] = [
          {
            'garment_id': 1,
            'name': 'Item 1',
            'category': 'top',
            'is_deleted': true,
          },
        ];
      await pumpOutfit(tester, outfit);
      await _openMenu(tester);
      await tester.tap(find.text(l10n.copyToMyOutfits));
      await tester.pumpAndSettle();
      expect(find.text(l10n.tripOutfitGarmentsDeleted), findsOneWidget);
    });
  });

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
