import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/features/widgets/trip/trip_legs_editor.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/location_result.dart';
import 'package:uwearis/data/trip.dart';
import 'package:uwearis/data/trip_outfit.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_edit_page.dart';
import 'package:uwearis/features/pages/wardrobe/select_garment_page.dart';
import 'package:uwearis/features/pages/wardrobe/trip_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/trip_outfit_detail_page.dart';
import 'package:uwearis/features/pages/wardrobe/trip_suitcase_page.dart';
import 'package:uwearis/features/widgets/common/buttons/accent_pill_button.dart';
import 'package:uwearis/features/widgets/common/buttons/action_button.dart';
import 'package:uwearis/features/widgets/common/cards/app_card_shell.dart';
import 'package:uwearis/features/widgets/common/cards/app_list_card.dart';
import 'package:uwearis/features/widgets/common/cards/generated_image_card.dart';
import 'package:uwearis/features/widgets/common/overlays/empty_state_placeholder.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';
import 'package:uwearis/features/widgets/garment/category_selector.dart';
import 'package:uwearis/features/widgets/trip/trip_outfit_tile.dart';

import '../../helpers/points_fixture.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/widget_harness.dart';

Trip _trip({List<TripLeg>? legs}) => Trip(
  id: '7',
  name: 'Kyoto Autumn',
  activities: const ['sightseeing'],
  legs:
      legs ??
      [
        TripLeg(
          location: LocationResult(
            name: 'Kyoto',
            latitude: 35,
            longitude: 135,
            timezone: 'Asia/Tokyo',
          ),
          dateRange: DateTimeRange(
            start: DateTime(2026, 11, 1),
            end: DateTime(2026, 11, 4),
          ),
        ),
      ],
);

Garment _garment(
  int id, {
  GarmentCategory category = GarmentCategory.top,
  bool deleted = false,
}) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  isDeleted: deleted,
);

final _top = _garment(1);
final _bottom = _garment(2, category: GarmentCategory.bottom);
final _shoes = _garment(3, category: GarmentCategory.shoes);
final _viableSuitcase = [_top, _bottom, _shoes];

Map<String, dynamic> _garmentJson(Garment g) => {
  'garment_id': g.id,
  'name': g.name,
  'category': g.category.name,
};

Map<String, dynamic> _outfitJson(
  int id, {
  String source = 'suggested',
  String? name,
  List<Garment>? garments,
  bool replaceable = false,
  String? imageUrl,
}) => {
  'id': id,
  'source': source,
  'name': ?name,
  'is_replaceable': replaceable,
  'result_image_url': ?imageUrl,
  'image_outfit_id': imageUrl == null ? null : 900 + id,
  'garments': [for (final g in garments ?? _viableSuitcase) _garmentJson(g)],
};

Map<String, dynamic> _collectionJson({
  List<Garment>? suitcase,
  List<Map<String, dynamic>> outfits = const [],
  int aiAdded = 0,
}) => {
  'trip_id': 7,
  'total_days': 4,
  'suggested_outfit_count': {'min': 4, 'max': 6},
  'suitcase_items': [
    for (final g in suitcase ?? _viableSuitcase) _garmentJson(g),
  ],
  'outfits': outfits,
  'refresh_batch_size': [
    for (final o in outfits)
      if (o['is_replaceable'] == true) o,
  ].length.clamp(0, 3),
  'ai_added_count': aiAdded,
  'ai_status': aiAdded > 0 ? 'ok' : 'no_new',
};

TripOutfitCollection _collection({
  List<Garment>? suitcase,
  List<Map<String, dynamic>> outfits = const [],
}) {
  final parsed = TripOutfitCollection.fromJson(
    _collectionJson(outfits: outfits),
  );
  // Keep the given Garment objects (isDeleted etc.) for the suitcase.
  return parsed.copyWith(suitcase: suitcase ?? _viableSuitcase);
}

/// Pumps [TripDetailsPage] with [tripDetailProvider] already holding
/// [detail] — what `openTripDetails` guarantees before pushing it.
Future<void> pumpDetails(
  WidgetTester tester, {
  Trip? trip,
  TripOutfitCollection detail = const TripOutfitCollection(),
}) {
  return pumpApp(
    tester,
    TripDetailsPage(trip: trip ?? _trip()),
    overrides: [
      tripDetailProvider.overrideWithBuild((_, _) => detail),
      profileProvider.overrideWith(SeededProfileNotifier.new),
    ],
  );
}

class _Recorded {
  final String method;
  final String path;
  final Object? body;
  const _Recorded(this.method, this.path, this.body);
  @override
  String toString() => '$method $path';
}

void main() {
  setUp(setUpFakeAuth);

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// One client for every request of a test (`runWithClient` asks for one
  /// per request). [respond] answers trip calls not handled by default.
  http.Client Function() tripClient(
    List<_Recorded> log, {
    Map<String, dynamic>? Function(_Recorded request)? respond,
  }) {
    final client = MockClient((request) async {
      final path = request.url.path.split('/trip_plans/7').last;
      final recorded = _Recorded(
        request.method,
        path,
        request.body.isEmpty ? null : jsonDecode(request.body),
      );
      if (path == '/packing-analysis') {
        return jsonResponse(
          envelope({'overall_advice': null, 'categories': []}),
        );
      }
      // Read after a try-on to show the balance; not a trip call.
      if (isPointsSummaryPath(path)) {
        return jsonResponse(envelope(pointsSummaryJson(balance: 4)));
      }
      log.add(recorded);
      final data = respond?.call(recorded);
      if (data != null) return jsonResponse(envelope(data));
      return jsonResponse(envelope({}), status: 404);
    });
    return () => client;
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  Future<void> openTile(WidgetTester tester) async {
    await tester.tap(find.byType(TripOutfitTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(TripOutfitDetailPage), findsOneWidget);
  }

  testWidgets('tapping a grid tile opens that outfit with its garments', (
    tester,
  ) async {
    await http.runWithClient(() async {
      useTallSurface(tester);
      await pumpDetails(
        tester,
        detail: _collection(
          outfits: [
            _outfitJson(1, name: 'Airport Layers'),
            _outfitJson(2, name: 'Museum Day'),
          ],
        ),
      );
      await settle(tester);

      expect(find.text('Item 1'), findsNothing);
      await tester.tap(find.text('Museum Day'));
      await tester.pumpAndSettle();

      expect(find.byType(TripOutfitDetailPage), findsOneWidget);
      // The outfit's name is the toolbar title, not repeated in the body.
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Museum Day'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Museum Day'),
        ),
        findsNothing,
      );
      expect(find.text('AI Pick'), findsNothing);
      expect(find.text('Garments (3)'), findsOneWidget);
      expect(find.text('Item 1'), findsOneWidget);
    }, tripClient([]));
  });

  testWidgets('renders the trip header, suitcase card and outfits section', (
    tester,
  ) async {
    final log = <_Recorded>[];
    await http.runWithClient(() async {
      useTallSurface(tester);
      await pumpDetails(tester);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Kyoto Autumn'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ListView),
          matching: find.text('Kyoto Autumn'),
        ),
        findsNothing,
      );
      expect(find.text('Itinerary'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Kyoto'),
          matching: find.byType(AppCardShell),
        ),
        findsOneWidget,
      );
      expect(find.text('Suitcase'), findsOneWidget);
      expect(find.text('Outfit Planner'), findsOneWidget);
      expect(find.text('Daily Outfit Plan'), findsNothing);
      expect(log, isEmpty, reason: 'the cached collection is not re-fetched');
    }, tripClient(log));
  });

  testWidgets('the toolbar shows a long trip name on one ellipsized line '
      'between the back button and the menu', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const longName =
        'Kyoto Autumn Leaves and Osaka Street Food Grand Tour 2026';
    await http.runWithClient(() async {
      await pumpDetails(
        tester,
        trip: Trip(
          id: '7',
          name: longName,
          activities: const [],
          legs: _trip().legs,
        ),
        detail: _collection(),
      );
      await settle(tester);

      final toolbarTitle = find.descendant(
        of: find.byType(AppBar),
        matching: find.text(longName),
      );
      final text = tester.widget<Text>(toolbarTitle);
      expect((text.maxLines, text.overflow), (1, TextOverflow.ellipsis));
      expect(
        tester.getRect(toolbarTitle).left,
        greaterThan(
          tester.getRect(find.byIcon(Icons.arrow_back_ios_new_rounded)).right,
        ),
      );
      expect(
        tester.getRect(toolbarTitle).right,
        lessThan(tester.getRect(find.byIcon(Icons.more_vert)).left),
      );
    }, tripClient([]));
  });

  testWidgets('the Suitcase card shows the packed count as its status', (
    tester,
  ) async {
    await http.runWithClient(() async {
      useTallSurface(tester);
      await pumpDetails(tester, detail: _collection());
      await settle(tester);

      final card = find.ancestor(
        of: find.text('Suitcase'),
        matching: find.byType(AppListCard),
      );
      expect(
        find.descendant(of: card, matching: find.text('3')),
        findsOneWidget,
      );
      expect(find.text('About 4–6 outfits suit a 4-day trip'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsNothing);
    }, tripClient([]));
  });

  testWidgets(
    'with nothing usable packed, the empty state points to the suitcase',
    (tester) async {
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(tester);
        await settle(tester);

        expect(
          find.text(
            'Start by adding garments or your saved outfits to the suitcase.',
          ),
          findsOneWidget,
        );
        expect(find.text('Let Uwearis Plan Your Trip'), findsNothing);

        // Same shape as the Outfits tab's empty state, straight on the page
        // under "Outfits (0)": icon, title, hint, action — no card.
        expect(find.text('Outfits (0)'), findsOneWidget);
        expect(find.text('No trip outfits yet'), findsOneWidget);
        final empty = tester.widget<EmptyStatePlaceholder>(
          find.byType(EmptyStatePlaceholder),
        );
        expect(empty.decoration, isNull);
        expect(empty.icon, Icons.style_outlined);

        await tester.tap(find.text('Open Suitcase'));
        await tester.pumpAndSettle();
        expect(find.byType(TripSuitcasePage), findsOneWidget);
      }, tripClient([]));
    },
  );

  testWidgets(
    'a viable suitcase with no outfits offers Plan Trip Outfits, which '
    'plans and renders the collection here',
    (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(tester, detail: _collection());
          await settle(tester);

          expect(find.text('Let Uwearis Plan Your Trip'), findsOneWidget);
          await tester.tap(find.text('Plan Trip Outfits'));
          await tester.pumpAndSettle();

          expect(log.single.toString(), 'POST /outfits/generate');
          expect(log.single.body, {'mode': 'plan'});
          expect(find.byType(TripOutfitTile), findsNWidgets(2));
          expect(find.text('Added 2 new AI outfits.'), findsOneWidget);
        },
        tripClient(
          log,
          respond: (r) => _collectionJson(
            outfits: [
              _outfitJson(1, name: 'Airport Layers', replaceable: true),
              _outfitJson(2, replaceable: true),
            ],
            aiAdded: 2,
          ),
        ),
      );
    },
  );

  testWidgets('grid tiles show the name and one tag — Edited over Kept over '
      'the source — and Refresh shows only while there is a replaceable '
      'suggestion', (tester) async {
    await http.runWithClient(() async {
      useTallSurface(tester);
      await pumpDetails(
        tester,
        detail: _collection(
          outfits: [
            _outfitJson(1, source: 'saved_outfit', name: 'Weekend'),
            _outfitJson(2, source: 'manual'),
            {..._outfitJson(3), 'is_pinned': true},
            _outfitJson(4),
            {
              ..._outfitJson(5, source: 'saved_outfit'),
              'is_manually_edited': true,
            },
            {..._outfitJson(6), 'is_pinned': true, 'is_manually_edited': true},
          ],
        ),
      );
      await settle(tester);

      expect(find.byType(TripOutfitTile), findsNWidgets(6));
      expect(find.text('Outfits (6)'), findsOneWidget);
      // 6 outfits reach the 4-day trip's suggested minimum of 4.
      expect(find.text('Good outfit variety for 4 days'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(find.textContaining('outfits suit a'), findsNothing);
      expect(
        find.ancestor(
          of: find.text('Outfit Planner'),
          matching: find.byType(AppCardShell),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.byType(TripOutfitTile).first,
          matching: find.byType(AppCardShell),
        ),
        findsNothing,
        reason: 'the grid sits under the card, not inside it',
      );
      expect(
        find.ancestor(
          of: find.text('Add AI Outfits'),
          matching: find.byType(AppCardShell),
        ),
        findsOneWidget,
      );
      expect(find.text('Weekend'), findsOneWidget);
      // Unnamed outfits fall back to their position.
      expect(find.text('Outfit 2'), findsOneWidget);
      expect(find.text('Saved'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);
      expect(find.text('AI Pick'), findsOneWidget);
      expect(find.text('Kept'), findsOneWidget);
      expect(find.text('Edited'), findsNWidgets(2));
      expect(find.text('Refresh AI Outfits'), findsNothing);
      expect(find.text('Add AI Outfits'), findsOneWidget);
      expect(find.text('Add Manually'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('Add AI Outfits'),
          matching: find.byType(ActionButton),
        ),
        findsOneWidget,
      );
    }, tripClient([]));
  });

  testWidgets('Refresh confirms with the backend batch size, not every '
      'replaceable outfit', (tester) async {
    final log = <_Recorded>[];
    await http.runWithClient(() async {
      useTallSurface(tester);
      await pumpDetails(
        tester,
        detail: _collection(
          outfits: [
            for (var i = 1; i <= 5; i++) _outfitJson(i, replaceable: true),
          ],
        ),
      );
      await settle(tester);

      await tester.tap(find.text('Refresh AI Outfits'));
      await tester.pumpAndSettle();
      expect(find.textContaining('replace 3 AI picks'), findsOneWidget);
    }, tripClient(log));
  });

  testWidgets(
    'Refresh confirms with the number of suggestions it replaces, and does '
    'nothing on Cancel',
    (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(
            tester,
            detail: _collection(
              outfits: [
                _outfitJson(1, source: 'saved_outfit'),
                _outfitJson(2, replaceable: true),
                _outfitJson(3, replaceable: true),
              ],
            ),
          );
          await settle(tester);

          await tester.tap(find.text('Refresh AI Outfits'));
          await tester.pumpAndSettle();
          expect(find.textContaining('replace 2 AI picks'), findsOneWidget);
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pumpAndSettle();
          expect(log, isEmpty);

          await tester.tap(find.text('Refresh AI Outfits'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Refresh'));
          await tester.pumpAndSettle();
          expect(log.single.body, {'mode': 'refresh'});
        },
        tripClient(
          log,
          respond: (_) => _collectionJson(
            outfits: [
              _outfitJson(1, source: 'saved_outfit'),
              _outfitJson(4, replaceable: true),
              _outfitJson(5, replaceable: true),
            ],
            aiAdded: 2,
          ),
        ),
      );
    },
  );

  testWidgets(
    'Add AI Outfits with nothing new says so and leaves the collection as it was',
    (tester) async {
      final log = <_Recorded>[];
      final outfits = [_outfitJson(1, source: 'saved_outfit')];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(tester, detail: _collection(outfits: outfits));
        await settle(tester);

        await tester.tap(find.text('Add AI Outfits'));
        await tester.pumpAndSettle();

        expect(log.single.body, {'mode': 'more'});
        expect(
          find.text(
            'No new outfit combinations found with your current suitcase.',
          ),
          findsOneWidget,
        );
        expect(find.byType(TripOutfitTile), findsOneWidget);
      }, tripClient(log, respond: (_) => _collectionJson(outfits: outfits)));
    },
  );

  testWidgets(
    'an outfit whose garment left the suitcase stays, marked missing, with '
    'try-on disabled; Add to Suitcase re-packs just that garment',
    (tester) async {
      final log = <_Recorded>[];
      final away = _garment(9, category: GarmentCategory.outer);
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(
            tester,
            detail: _collection(
              outfits: [
                _outfitJson(1, garments: [..._viableSuitcase, away]),
              ],
            ),
          );
          await settle(tester);
          expect(
            find.descendant(
              of: find.byType(TripOutfitTile),
              matching: find.byIcon(Icons.error),
            ),
            findsOneWidget,
          );

          await openTile(tester);
          expect(find.text('Missing 1 garment'), findsOneWidget);
          final generate = tester.widget<AccentPillButton>(
            find.widgetWithText(AccentPillButton, 'Generate Outfit'),
          );
          expect(generate.enabled, isFalse);

          await tester.tap(find.text('Add to Suitcase'));
          await tester.pumpAndSettle();

          final add = log.firstWhere((r) => r.path == '/suitcase-items');
          expect(add.body, {
            'garment_ids': [9],
          });
          expect(find.text('Missing 1 garment'), findsNothing);
        },
        tripClient(
          log,
          respond: (r) {
            if (r.path == '/suitcase-items') {
              return {
                'suitcase_items': [
                  for (final g in [..._viableSuitcase, away]) _garmentJson(g),
                ],
              };
            }
            if (r.method == 'POST' && r.path == '/outfits/sync') {
              return _collectionJson(
                suitcase: [..._viableSuitcase, away],
                outfits: [
                  _outfitJson(1, garments: [..._viableSuitcase, away]),
                ],
              );
            }
            return null;
          },
        ),
      );
    },
  );

  testWidgets(
    'a garment deleted from the closet can only be replaced by editing',
    (tester) async {
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(
            outfits: [
              {
                ..._outfitJson(1),
                'garments': [
                  _garmentJson(_top),
                  {..._garmentJson(_bottom), 'is_deleted': true},
                  _garmentJson(_shoes),
                ],
              },
            ],
          ),
        );
        await settle(tester);
        await openTile(tester);

        expect(find.text('Missing 1 garment'), findsOneWidget);
        expect(
          find.text(
            'A garment was deleted from your closet — edit this outfit to '
            'replace it.',
          ),
          findsOneWidget,
        );
        expect(find.text('Add to Suitcase'), findsNothing);
        expect(
          find.widgetWithText(AccentPillButton, 'Edit Outfit'),
          findsOneWidget,
        );
      }, tripClient([]));
    },
  );

  group('outfit editing sends garment_ids in slot order', () {
    final outer = _garment(4, category: GarmentCategory.outer);

    Future<void> pickInEditor(WidgetTester tester, String name) async {
      await tester.tap(
        find.descendant(
          of: find.byType(SelectGarmentPage),
          matching: find.text(name),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Edit Outfit: backing out sends nothing; Confirm PATCHes the '
        'edited outfit tops → outer → bottom → shoes', (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(
            tester,
            detail: _collection(
              suitcase: [..._viableSuitcase, outer],
              outfits: [
                _outfitJson(1, garments: [_shoes, _bottom, _top]),
              ],
            ),
          );
          await settle(tester);
          await openTile(tester);

          Future<void> openEditor() async {
            await tester.tap(find.byIcon(Icons.more_vert));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Edit Outfit'));
            await tester.pumpAndSettle();
            expect(find.byType(OutfitEditPage), findsOneWidget);
          }

          await openEditor();
          Navigator.of(tester.element(find.byType(OutfitEditPage))).pop();
          await tester.pumpAndSettle();
          expect(log, isEmpty);

          await openEditor();
          await tester.tap(find.text('Add Garment'));
          await tester.pumpAndSettle();
          await pickInEditor(tester, 'Item 4');
          await tester.tap(find.text('Confirm'));
          await tester.pumpAndSettle();

          expect(log.map((r) => r.toString()), ['PATCH /outfits/1']);
          expect(log.single.body, {
            'garment_ids': [1, 4, 2, 3],
          });
        },
        tripClient(
          log,
          respond: (r) => r.method == 'PATCH'
              ? _collectionJson(
                  suitcase: [..._viableSuitcase, outer],
                  outfits: [
                    _outfitJson(1, garments: [_top, outer, _bottom, _shoes]),
                  ],
                )
              : null,
        ),
      );
    });

    testWidgets('Add Manually: backing out sends nothing; Confirm POSTs the '
        'picks in slot order, not pick order', (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(tester, detail: _collection());
          await settle(tester);

          await tester.tap(find.text('Add Manually'));
          await tester.pumpAndSettle();
          expect(find.byType(OutfitEditPage), findsOneWidget);
          Navigator.of(tester.element(find.byType(OutfitEditPage))).pop();
          await tester.pumpAndSettle();
          expect(log, isEmpty);

          await tester.tap(find.text('Add Manually'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Add Garment'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.descendant(
              of: find.byType(CategorySelector),
              matching: find.text('Shoes'),
            ),
          );
          await tester.pumpAndSettle();
          await pickInEditor(tester, 'Item 3');
          for (final name in ['Item 2', 'Item 1']) {
            await tester.tap(find.text('Add Garment'));
            await tester.pumpAndSettle();
            await tester.tap(
              find.descendant(
                of: find.byType(CategorySelector),
                matching: find.text(name == 'Item 2' ? 'Bottom' : 'Top'),
              ),
            );
            await tester.pumpAndSettle();
            await pickInEditor(tester, name);
          }
          await tester.tap(find.text('Confirm'));
          await tester.pumpAndSettle();

          expect(log.map((r) => r.toString()), ['POST /outfits']);
          expect(log.single.body, {
            'garment_ids': [1, 2, 3],
          });
        },
        tripClient(
          log,
          respond: (r) => r.method == 'POST' && r.path == '/outfits'
              ? _collectionJson(outfits: [_outfitJson(1, source: 'manual')])
              : null,
        ),
      );
    });
  });

  testWidgets('Keep and Remove from Trip go through the outfit page menu, '
      'and removing returns to the grid', (tester) async {
    final log = <_Recorded>[];
    await http.runWithClient(
      () async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1, replaceable: true)]),
        );
        await settle(tester);
        await openTile(tester);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Keep Outfit'));
        await tester.pumpAndSettle();
        expect(log.last.toString(), 'PATCH /outfits/1');
        expect(log.last.body, {'is_pinned': true});
        // No tags on this page; the menu reflects the kept state instead.
        expect(find.text('Kept'), findsNothing);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        expect(find.text("Don't Keep"), findsOneWidget);
        await tester.tap(find.text('Remove from Trip'));
        await tester.pumpAndSettle();
        expect(find.text('Remove from trip?'), findsOneWidget);
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();

        expect(log.last.toString(), 'DELETE /outfits/1');
        expect(find.byType(TripOutfitDetailPage), findsNothing);
        expect(find.byType(TripOutfitTile), findsNothing);
      },
      tripClient(
        log,
        respond: (r) => switch (r.method) {
          'PATCH' => _collectionJson(
            outfits: [
              {..._outfitJson(1), 'is_pinned': true},
            ],
          ),
          'DELETE' => _collectionJson(),
          _ => null,
        },
      ),
    );
  });

  testWidgets('Generate Outfit on the outfit page renders its try-on', (
    tester,
  ) async {
    final log = <_Recorded>[];
    await http.runWithClient(
      () async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1, replaceable: true)]),
        );
        await settle(tester);
        await openTile(tester);
        expect(find.text('Generate Outfit'), findsOneWidget);

        await tester.tap(find.text('Generate Outfit'));
        // Not pumpAndSettle: the network image placeholder never settles.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        expect(log.single.toString(), 'POST /outfits/1/try-on');
        expect(find.byType(GeneratedImageCard), findsOneWidget);
        expect(find.text('4 points left'), findsOneWidget);
        expect(find.text('Generate Outfit'), findsNothing);
      },
      tripClient(
        log,
        respond: (_) => _collectionJson(
          outfits: [_outfitJson(1, imageUrl: 'https://example.com/outfit.jpg')],
        ),
      ),
    );
  });

  group('Clear Trip', () {
    Future<void> chooseClearTrip(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear Trip'));
      await tester.pumpAndSettle();
    }

    testWidgets('confirming empties the outfits and suitcase in one request', (
      tester,
    ) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(
            tester,
            detail: _collection(outfits: [_outfitJson(1), _outfitJson(2)]),
          );
          await settle(tester);
          expect(find.byType(TripOutfitTile), findsNWidgets(2));

          await chooseClearTrip(tester);
          expect(
            find.textContaining('Remove every outfit and packed garment'),
            findsOneWidget,
          );
          await tester.tap(find.text('Clear'));
          await tester.pumpAndSettle();

          expect(log.map((r) => r.toString()), ['POST /clear']);
          expect(find.byType(TripOutfitTile), findsNothing);
        },
        tripClient(
          log,
          respond: (r) => r.method == 'POST' && r.path == '/clear'
              ? _collectionJson(suitcase: const [])
              : null,
        ),
      );
    });

    testWidgets('cancelling sends nothing', (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1)]),
        );
        await settle(tester);

        await chooseClearTrip(tester);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();

        expect(log, isEmpty);
        expect(find.byType(TripOutfitTile), findsOneWidget);
      }, tripClient(log));
    });

    testWidgets('is unavailable when the trip has nothing to clear', (
      tester,
    ) async {
      final log = <_Recorded>[];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: TripOutfitCollection.fromJson(
            _collectionJson(suitcase: const []),
          ),
        );
        await settle(tester);

        await chooseClearTrip(tester);

        expect(find.textContaining('Remove every outfit'), findsNothing);
        expect(log, isEmpty);
      }, tripClient(log));
    });
  });

  testWidgets('Edit Itinerary: Save starts disabled, enables once a leg is '
      'removed, persists the change and re-reads the collection', (
    tester,
  ) async {
    final log = <_Recorded>[];
    await http.runWithClient(
      () async {
        useTallSurface(tester);
        final trip = _trip(
          legs: [
            TripLeg(
              location: LocationResult(
                name: 'Kyoto',
                latitude: 35,
                longitude: 135,
                timezone: 'Asia/Tokyo',
              ),
              dateRange: DateTimeRange(
                start: DateTime(2026, 11, 1),
                end: DateTime(2026, 11, 4),
              ),
            ),
            TripLeg(
              location: LocationResult(
                name: 'Osaka',
                latitude: 34,
                longitude: 135,
                timezone: 'Asia/Tokyo',
              ),
              dateRange: DateTimeRange(
                start: DateTime(2026, 11, 4),
                end: DateTime(2026, 11, 6),
              ),
            ),
          ],
        );
        await pumpDetails(tester, trip: trip);
        await settle(tester);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit Itinerary'));
        await tester.pumpAndSettle();

        Finder saveButtonFinder() => find.byType(ElevatedButton).last;
        ElevatedButton saveButton() =>
            tester.widget<ElevatedButton>(saveButtonFinder());

        expect(saveButton().onPressed, isNull);

        // Remove Osaka; remove badges are disabled only for a single leg.
        await tester.tap(
          find
              .descendant(
                of: find.byType(TripLegsEditor),
                matching: find.byIcon(Icons.close),
              )
              .last,
        );
        await tester.pump();
        expect(saveButton().onPressed, isNotNull);

        await tester.tap(saveButtonFinder());
        await tester.pumpAndSettle();

        final patch = log.firstWhere((r) => r.method == 'PATCH');
        final legs = (patch.body as Map)['legs'] as List;
        expect(legs, hasLength(1));
        expect(legs.single['location'], 'Kyoto');
        expect(log.map((r) => r.toString()), contains('POST /outfits/sync'));
      },
      tripClient(
        log,
        respond: (r) => switch ((r.method, r.path)) {
          ('PATCH', '') => {},
          ('POST', '/outfits/sync') => _collectionJson(),
          _ => null,
        },
      ),
    );
  });

  // TripsPage.handleCreateTrip pushes TripSuitcasePage directly, not via
  // _openSuitcase; the plan reaches this page through tripDetailProvider.
  testWidgets(
    'outfits planned on a Suitcase page pushed directly on top of this page '
    '(the just-created-trip flow) show up on return',
    (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(
        () async {
          useTallSurface(tester);
          await pumpDetails(tester, detail: _collection());
          await settle(tester);
          expect(find.text('Let Uwearis Plan Your Trip'), findsOneWidget);

          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator),
          );
          navigator.push(
            MaterialPageRoute(builder: (_) => TripSuitcasePage(trip: _trip())),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('Plan Trip Outfits'));
          await tester.pumpAndSettle();

          expect(find.byType(TripSuitcasePage), findsNothing);
          expect(find.byType(TripOutfitTile), findsOneWidget);
          expect(find.text('Let Uwearis Plan Your Trip'), findsNothing);
          expect(
            log.where((r) => r.path == '/outfits' || r.path == '/outfits/sync'),
            isEmpty,
            reason: 'both pages render from the cached collection',
          );
        },
        tripClient(
          log,
          respond: (r) => r.path == '/outfits/generate'
              ? _collectionJson(
                  outfits: [_outfitJson(1, replaceable: true)],
                  aiAdded: 1,
                )
              : null,
        ),
      );
    },
  );

  testWidgets('expired signed image URLs trigger one background reload', (
    tester,
  ) async {
    final log = <_Recorded>[];
    // An already-expired GCS signed URL.
    const stale =
        'https://storage.googleapis.com/b/o.jpg?X-Goog-Date=20200101T000000Z'
        '&X-Goog-Expires=60';
    await http.runWithClient(
      () async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1, imageUrl: stale)]),
        );
        await tester.pumpAndSettle();

        expect(log.map((r) => r.toString()), ['GET /outfits']);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TripDetailsPage)),
        );
        expect(
          container.read(tripDetailProvider(7)).value!.outfits.single.name,
          'Fresh',
        );
      },
      tripClient(
        log,
        respond: (_) =>
            _collectionJson(outfits: [_outfitJson(1, name: 'Fresh')]),
      ),
    );
  });

  group('a trip outfit try-on that loses its reply', () {
    const tryOnPath = '/trip_plans/7/outfits/1/try-on';

    /// [onTryOn] answers the render; [trip] what re-reading the trip shows.
    http.Client Function() client({
      required Future<http.Response> Function() onTryOn,
      required Map<String, dynamic> Function() trip,
      List<String>? posts,
    }) {
      final c = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith(tryOnPath)) {
          posts?.add(path);
          return onTryOn();
        }
        if (isPointsSummaryPath(path)) {
          return jsonResponse(envelope(pointsSummaryJson(balance: 4)));
        }
        if (request.method == 'GET' && path.endsWith('/trip_plans/7/outfits')) {
          return jsonResponse(envelope(trip()));
        }
        return jsonResponse(envelope({}), status: 404);
      });
      return () => c;
    }

    Map<String, dynamic> withImage() => _collectionJson(
      outfits: [_outfitJson(1, imageUrl: 'https://example.com/new.jpg')],
    );
    Map<String, dynamic> withoutImage() =>
        _collectionJson(outfits: [_outfitJson(1, replaceable: true)]);

    Future<void> open(WidgetTester tester) async {
      useTallSurface(tester);
      await pumpDetails(
        tester,
        detail: _collection(outfits: [_outfitJson(1, replaceable: true)]),
      );
      await settle(tester);
      await openTile(tester);
    }

    Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 80 && !done(); i++) {
        await tester.pump(const Duration(seconds: 5));
      }
    }

    // Once the image is in, the page no longer offers to generate it.
    bool rendered() =>
        find.text('Generate Outfit').evaluate().isEmpty &&
        find.byType(LoadingOverlay).evaluate().isEmpty;

    testWidgets('mid-render: Stop Waiting is offered and a back asks first', (
      tester,
    ) async {
      final pending = Completer<http.Response>();
      await http.runWithClient(() async {
        await open(tester);
        await tester.tap(find.text('Generate Outfit'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Stop Waiting'), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Stop Waiting?'), findsOneWidget);
        await tester.tap(find.text('Keep Waiting'));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TripOutfitDetailPage), findsOneWidget);

        pending.complete(jsonResponse(envelope(withImage())));
        await tester.pump(const Duration(seconds: 1));
      }, client(onTryOn: () => pending.future, trip: withoutImage));
    });

    testWidgets('recovered from the trip once its image appears, without a '
        'second render', (tester) async {
      final posts = <String>[];
      var reads = 0;
      await http.runWithClient(
        () async {
          await open(tester);
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          await pumpUntil(tester, rendered);
          expect(rendered(), isTrue);
          expect(posts, hasLength(1));
        },
        client(
          onTryOn: () async =>
              jsonResponse({'success': false, 'message': 'x'}, status: 504),
          trip: () => ++reads < 3 ? withoutImage() : withImage(),
          posts: posts,
        ),
      );
    });

    testWidgets('unknown: says so; the next tap re-reads, then asks before '
        'rendering again', (tester) async {
      final posts = <String>[];
      var landed = false;
      await http.runWithClient(
        () async {
          await open(tester);
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          final unknown = find.text(
            "We couldn't confirm whether this try-on finished. If it did, it "
            'will appear in Outfits.',
          );
          await pumpUntil(tester, () => unknown.evaluate().isNotEmpty);
          expect(unknown, findsOneWidget);
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pump(const Duration(milliseconds: 300));

          // Still nothing: ask first; Cancel sends nothing.
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Try Again?'), findsOneWidget);
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pump(const Duration(milliseconds: 300));
          expect(posts, hasLength(1));

          // It landed meanwhile: shown without asking or rendering.
          landed = true;
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Try Again?'), findsNothing);
          expect(rendered(), isTrue);
          expect(posts, hasLength(1));
        },
        client(
          onTryOn: () async => throw TimeoutException('slow'),
          trip: () => landed ? withImage() : withoutImage(),
          posts: posts,
        ),
      );
    });

    // C1: the session ending before the try-on's outcome is known.
    final failed = find.text('Failed to generate outfit');
    final unknown = find.text(
      "We couldn't confirm whether this try-on finished. If it did, it will "
      'appear in Outfits.',
    );
    final sessionExpired = find.text('Session Expired');

    Future<void> closeDialogs(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        final buttons = find.byKey(AppDialog.dismissButtonKey);
        if (buttons.evaluate().isEmpty) break;
        await tester.tap(buttons.last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
      while (tester.takeException() != null) {}
    }

    void expireSession(WidgetTester tester) => unawaited(
      AuthExpiredHandler.handle(
        tester.element(find.byType(TripOutfitDetailPage)),
      ),
    );

    testWidgets('the reply landing after the session ended: no failure over '
        'Session Expired, nothing applied, nothing sent again', (tester) async {
      final pending = Completer<http.Response>();
      final posts = <String>[];
      await http.runWithClient(
        () async {
          await open(tester);
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expireSession(tester);
          await tester.pump();
          await tester.pump();
          pending.complete(jsonResponse(envelope(withImage())));
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(seconds: 1));
          }

          final shown = {
            'failed': failed.evaluate().length,
            'unknown': unknown.evaluate().length,
            'sessionExpired': sessionExpired.evaluate().length,
            'posts': posts.length,
            'applied': find.text('Generate Outfit').evaluate().isEmpty,
          };
          await closeDialogs(tester);
          expect(shown, {
            'failed': 0,
            'unknown': 0,
            'sessionExpired': 1,
            'posts': 1,
            'applied': false,
          });
        },
        client(onTryOn: () => pending.future, trip: withoutImage, posts: posts),
      );
    });

    testWidgets('the session ending while the trip is re-read: no delayed '
        '"outcome unknown" over Session Expired, no new try-on', (
      tester,
    ) async {
      final posts = <String>[];
      await http.runWithClient(
        () async {
          await open(tester);
          await tester.tap(find.text('Generate Outfit'));
          await tester.pump();
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(seconds: 1));
          }
          expireSession(tester);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(seconds: 5));
          }

          final shown = {
            'failed': failed.evaluate().length,
            'unknown': unknown.evaluate().length,
            'sessionExpired': sessionExpired.evaluate().length,
            'posts': posts.length,
          };
          await closeDialogs(tester);
          expect(shown, {
            'failed': 0,
            'unknown': 0,
            'sessionExpired': 1,
            'posts': 1,
          });
        },
        client(
          onTryOn: () async =>
              jsonResponse({'success': false, 'message': 'x'}, status: 504),
          trip: withoutImage,
          posts: posts,
        ),
      );
    });
  });

  // P2-1 batch 3: the Trip confirm dialogs now come from showConfirmDialog.
  // Each keeps its texts and destructive style; cancelling sends nothing.
  group('confirm dialogs', () {
    AppDialog dialog(WidgetTester tester) =>
        tester.widget<AppDialog>(find.byType(AppDialog));

    Future<void> cancel(WidgetTester tester) async {
      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pumpAndSettle();
    }

    testWidgets('Refresh is a plain confirm and Clear Trip a destructive one', (
      tester,
    ) async {
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(
            outfits: [_outfitJson(1, replaceable: true), _outfitJson(2)],
          ),
        );
        await settle(tester);

        await tester.tap(find.text('Refresh AI Outfits'));
        await tester.pumpAndSettle();
        expect(dialog(tester).title, 'Refresh AI picks?');
        expect(dialog(tester).primaryLabel, 'Refresh');
        expect(dialog(tester).destructive, isFalse);
        await cancel(tester);

        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear Trip'));
        await tester.pumpAndSettle();
        expect(dialog(tester).title, 'Clear Trip');
        expect(dialog(tester).primaryLabel, 'Clear');
        expect(dialog(tester).destructive, isTrue);
        await cancel(tester);
      }, tripClient([]));
    });

    testWidgets('Delete Trip: destructive; Cancel deletes nothing and stays', (
      tester,
    ) async {
      final log = <_Recorded>[];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1)]),
        );
        await settle(tester);
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete Trip'));
        await tester.pumpAndSettle();

        expect(dialog(tester).title, 'Delete Trip');
        expect(
          dialog(tester).body,
          'Are you sure you want to delete this trip?',
        );
        expect(dialog(tester).primaryLabel, 'Delete');
        expect(dialog(tester).destructive, isTrue);
        await cancel(tester);
        expect(log.where((r) => r.method == 'DELETE'), isEmpty);
        expect(find.byType(TripDetailsPage), findsOneWidget);
      }, tripClient(log));
    });

    testWidgets('Remove from Trip: destructive; Cancel removes nothing and '
        'stays on the outfit', (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(outfits: [_outfitJson(1)]),
        );
        await settle(tester);
        await openTile(tester);
        await tester.tap(find.byIcon(Icons.more_vert));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove from Trip'));
        await tester.pumpAndSettle();

        expect(dialog(tester).title, 'Remove from trip?');
        expect(dialog(tester).primaryLabel, 'Remove');
        expect(dialog(tester).destructive, isTrue);
        await cancel(tester);
        expect(log.where((r) => r.method == 'DELETE'), isEmpty);
        expect(find.byType(TripOutfitDetailPage), findsOneWidget);
      }, tripClient(log));
    });

    testWidgets('Regenerate (an outfit with an image): a plain confirm; '
        'Cancel renders nothing', (tester) async {
      final log = <_Recorded>[];
      await http.runWithClient(() async {
        useTallSurface(tester);
        await pumpDetails(
          tester,
          detail: _collection(
            outfits: [_outfitJson(1, imageUrl: 'https://example.com/1.jpg')],
          ),
        );
        await settle(tester);
        // The image's spinner never settles: fixed pumps cover the push.
        await tester.tap(find.byType(TripOutfitTile).first);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(TripOutfitDetailPage), findsOneWidget);
        await tester.tap(find.byIcon(Icons.refresh));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(dialog(tester).title, 'Regenerate this image?');
        expect(dialog(tester).primaryLabel, 'Regenerate');
        expect(dialog(tester).destructive, isFalse);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AppDialog), findsNothing);
        expect(log.where((r) => r.path.endsWith('/try-on')), isEmpty);
      }, tripClient(log));
    });
  });

  // P2-2: deleting from Trip Details goes through the shared flow, then
  // leaves the page. Details sits on a base page, so an extra pop shows.
  group('delete the trip', () {
    late List<String> deletes;
    late Completer<http.Response>? hold;
    late http.Response Function() reply;

    setUp(() {
      deletes = [];
      hold = null;
      reply = () => jsonResponse(envelope(null));
    });

    http.Client Function() client() {
      final c = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'DELETE') {
          deletes.add(path);
          final gate = hold;
          if (gate != null) return gate.future;
          return reply();
        }
        if (path.endsWith('/packing-analysis')) {
          return jsonResponse(
            envelope({'overall_advice': null, 'categories': []}),
          );
        }
        if (isPointsSummaryPath(path)) {
          return jsonResponse(envelope(pointsSummaryJson(balance: 4)));
        }
        return jsonResponse(envelope({}), status: 404);
      });
      return () => c;
    }

    Future<void> openDetails(WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TripDetailsPage(trip: _trip()),
                ),
              ),
              child: const Text('base page'),
            ),
          ),
        ),
        overrides: [
          tripDetailProvider.overrideWithBuild(
            (_, _) => _collection(outfits: [_outfitJson(1)]),
          ),
        ],
      );
      await tester.tap(find.text('base page'));
      await tester.pumpAndSettle();
      expect(find.byType(TripDetailsPage), findsOneWidget);
    }

    Future<void> confirmDelete(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete Trip'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pump();
    }

    testWidgets('success leaves Trip Details for the page beneath it', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await openDetails(tester);
        await confirmDelete(tester);
        await tester.pumpAndSettle();

        expect(deletes, ['/api/v1/trip_plans/7']);
        expect(find.byType(LoadingOverlay), findsNothing);
        expect(find.byType(TripDetailsPage), findsNothing);
        expect(find.text('base page'), findsOneWidget);
      }, client());
    });

    testWidgets('B1: a system back during the delete closes nothing; once it '
        'lands only Trip Details leaves', (tester) async {
      hold = Completer();
      await http.runWithClient(() async {
        await openDetails(tester);
        await confirmDelete(tester);
        await tester.binding.handlePopRoute(); // Android back
        await tester.pump();
        final overlayAfterBack = find.byType(LoadingOverlay).evaluate().length;
        final detailsAfterBack = find.byType(TripDetailsPage).evaluate().length;

        hold!.complete(jsonResponse(envelope(null)));
        await tester.pump();
        await tester.pumpAndSettle();
        expect(
          {
            'overlay after back': overlayAfterBack,
            'Details after back': detailsAfterBack,
            'Details after delete': find
                .byType(TripDetailsPage)
                .evaluate()
                .length,
            'base page after delete': find.text('base page').evaluate().length,
          },
          {
            'overlay after back': 1,
            'Details after back': 1,
            'Details after delete': 0,
            'base page after delete': 1,
          },
        );
      }, client());
    });

    testWidgets('an expired session closes only the overlay; Details is not '
        'popped', (tester) async {
      reply = () => jsonResponse({'success': false}, status: 401);
      await http.runWithClient(() async {
        await openDetails(tester);
        await confirmDelete(tester);
        await tester.pumpAndSettle();

        expect(find.text('Session Expired'), findsOneWidget);
        expect(find.byType(LoadingOverlay), findsNothing);
        expect(find.byType(TripDetailsPage), findsOneWidget);
        expect(find.text('base page', skipOffstage: false), findsOneWidget);
      }, client());
    });

    testWidgets('Details going away mid-delete: no overlay left, no error, '
        'the page beneath is not popped', (tester) async {
      hold = Completer();
      await http.runWithClient(() async {
        await openDetails(tester);
        final detailsRoute = ModalRoute.of(
          tester.element(find.byType(TripDetailsPage)),
        )!;
        await confirmDelete(tester);
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .removeRoute(detailsRoute);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(TripDetailsPage), findsNothing, reason: 'disposed');

        hold!.complete(jsonResponse(envelope(null)));
        await tester.pump();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(deletes, hasLength(1));
        expect(find.byType(LoadingOverlay), findsNothing);
        expect(find.text('base page'), findsOneWidget);
      }, client());
    });

    testWidgets('a failure shows the existing error and stays on Details', (
      tester,
    ) async {
      reply = () => jsonResponse({
        'success': false,
        'message': 'boom',
        'data': null,
        'error_code': 'INTERNAL_SERVER_ERROR',
      }, status: 500);
      await http.runWithClient(() async {
        await openDetails(tester);
        await confirmDelete(tester);
        await tester.pumpAndSettle();

        expect(find.text('Failed to delete trip'), findsOneWidget);
        expect(find.byType(LoadingOverlay), findsNothing);
        expect(find.byType(TripDetailsPage), findsOneWidget);
      }, client());
    });
  });
}
