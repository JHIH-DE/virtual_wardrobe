import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/adjustment_options_provider.dart';
import 'package:uwearis/core/providers/backgrounds_provider.dart';
import 'package:uwearis/data/background_option.dart';
import 'package:uwearis/features/widgets/common/fields/chip_tab_row.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';
import 'package:uwearis/features/widgets/common/images/app_image.dart';
import 'package:uwearis/features/widgets/common/images/app_spinner.dart';
import 'package:uwearis/features/widgets/garment/outfit_garment_row.dart';
import 'package:uwearis/features/widgets/outfit/outfit_background_field.dart';
import 'package:uwearis/core/providers/sub_category_provider.dart';
import 'package:uwearis/data/garment_sub_category.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/core/utils/generate_try_on_preference.dart';
import 'package:uwearis/data/garment_adjustment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/profile_data.dart';
import 'package:uwearis/data/user_profile.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/select_garment_page.dart';
import 'package:uwearis/features/widgets/common/app_divider.dart';
import 'package:uwearis/features/widgets/common/buttons/action_disc_button.dart';
import 'package:uwearis/features/widgets/common/buttons/bottom_action_button.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_action_card.dart';
import 'package:uwearis/features/widgets/common/cards/category_tag.dart';
import 'package:uwearis/features/widgets/common/overlays/picker_sheet.dart';
import 'package:uwearis/app/theme/app_text_styles.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';
import 'package:uwearis/features/widgets/garment/garment_collage.dart';

import '../../helpers/points_fixture.dart';
import '../../helpers/ai_styling.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

/// A closet whose first fetch finishes only when [release] completes.
class _SlowGarments extends GarmentsNotifier {
  _SlowGarments(this._items, this.release);
  final List<Garment> _items;
  final Completer<void> release;

  @override
  Future<List<Garment>> build() async {
    await release.future;
    return _items;
  }
}

Garment _garment({
  required int id,
  required GarmentCategory category,
  String name = 'Item',
  String subCategory = '',
  String? cropLength,
  List<String> adjustmentOptions = const [],
}) {
  return Garment(
    id: id,
    garmentId: id,
    name: name,
    category: category,
    subCategory: subCategory,
    cropLength: cropLength,
    adjustmentOptions: adjustmentOptions,
    uploadUrl: '',
    objectName: '',
  );
}

AdjustmentDefinition _def(String key, String label, Map<int, String> opts) =>
    AdjustmentDefinition(
      key: key,
      label: label,
      options: [
        for (final e in opts.entries)
          AdjustmentOption(code: e.key, label: e.value),
      ],
    );

final _adjustmentTable = {
  for (final d in [
    _def('zipper', 'Jacket zipper', {1: 'Zipped', 3: 'Open'}),
    _def('hem', 'Hem', {1: 'Untucked', 2: 'Tucked', 3: 'Front tuck'}),
    _def('sleeve', 'Sleeves', {1: 'Natural', 2: 'Rolled'}),
    _def('boots_pants', 'Boots & pants', {1: 'Over', 2: 'Tucked in'}),
    _def('pant_cuff', 'Pant hem', {1: 'Natural', 2: 'Cuffed'}),
  ])
    d.key: d,
};

/// Part of the backend's list (2026-11-22), in its display order: grouped
/// indoor → urban → nature, each with the backend's `label`. No preview URLs,
/// so the sheet never reaches the network.
const _backgrounds = [
  BackgroundOption(id: 0, name: 'default_fitting_room', label: 'Fitting Room'),
  BackgroundOption(id: 8, name: 'coffeehouse', label: 'Coffeehouse'),
  BackgroundOption(id: 9, name: 'living_room', label: 'Living Room'),
  BackgroundOption(
    id: 7,
    name: 'tokyo_street_1',
    label: 'Tokyo Street 1',
    category: BackgroundCategory.urban,
  ),
  BackgroundOption(
    id: 16,
    name: 'tokyo_street_2',
    label: 'Tokyo Street 2',
    category: BackgroundCategory.urban,
  ),
  BackgroundOption(
    id: 5,
    name: 'new_york_street_1',
    label: 'New York Street 1',
    category: BackgroundCategory.urban,
  ),
  BackgroundOption(
    id: 6,
    name: 'paris_street_1',
    label: 'Paris Street 1',
    category: BackgroundCategory.urban,
  ),
  BackgroundOption(
    id: 20,
    name: 'beach',
    label: 'Beach',
    category: BackgroundCategory.nature,
  ),
];

/// The Reference Look card's remove button.
Finder _removeReferenceLook() => find.descendant(
  of: find.byWidgetPredicate(
    (w) => w.runtimeType.toString() == '_ReferenceLookSection',
  ),
  matching: find.byIcon(Icons.close),
);

/// Add Garment's card while nothing is picked, else the list's Add action.
Finder _addGarment() {
  final card = find.text('Add Garment');
  return card.evaluate().isNotEmpty
      ? card
      : find.descendant(
          of: find.byType(OutfitGarmentList),
          matching: find.text('Add'),
        );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setUpFakeAuth();
  });

  final closet = [
    _garment(
      id: 1,
      category: GarmentCategory.top,
      name: 'Tee',
      adjustmentOptions: const ['sleeve'],
    ),
    _garment(id: 2, category: GarmentCategory.bottom, name: 'Jeans'),
    _garment(id: 3, category: GarmentCategory.shoes, name: 'Sneakers'),
  ];

  List<Override> closetOverride([
    List<Garment>? pool,
    Future<List<BackgroundOption>> Function()? loadBackgrounds,
    ProfileData profile = SeededProfileNotifier.withVirtualModel,
  ]) => [
    garmentsProvider.overrideWith(
      () => SeededGarmentsNotifier(pool ?? closet, refreshReseeds: true),
    ),
    adjustmentOptionsProvider.overrideWith((ref, _) async => _adjustmentTable),
    subCategoryCatalogProvider.overrideWith(
      (ref, _) async => SubCategoryCatalog(const {}),
    ),
    backgroundsProvider.overrideWith(
      (ref, _) => (loadBackgrounds ?? () async => _backgrounds)(),
    ),
    // A try-on needs a virtual model.
    profileProvider.overrideWith(() => SeededProfileNotifier(profile)),
  ];

  // A viewport tall enough that the whole ListView is laid out at once, so
  // slots/customization below the first screenful are in the tree.
  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('opening the page never shows the closet loading; '
      'Add Garment waits for it, then opens the picker', (tester) async {
    useTallSurface(tester);
    final release = Completer<void>();
    await pumpApp(
      tester,
      const CreateOutfitPage(),
      overrides: [
        garmentsProvider.overrideWith(() => _SlowGarments(closet, release)),
        adjustmentOptionsProvider.overrideWith(
          (ref, _) async => _adjustmentTable,
        ),
      ],
    );
    await tester.pump();
    expect(find.byType(LoadingOverlay), findsNothing);

    await tester.tap(_addGarment());
    await tester.pump();
    expect(find.byType(LoadingOverlay), findsOneWidget);
    expect(find.byType(SelectGarmentPage), findsNothing);

    release.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingOverlay), findsNothing);
    expect(find.byType(SelectGarmentPage), findsOneWidget);
  });

  testWidgets('AI Styling from the menu waits for a loading closet, '
      'then opens its dialog', (tester) async {
    useTallSurface(tester);
    final release = Completer<void>();
    await pumpApp(
      tester,
      const CreateOutfitPage(),
      overrides: [
        garmentsProvider.overrideWith(() => _SlowGarments(closet, release)),
        adjustmentOptionsProvider.overrideWith(
          (ref, _) async => _adjustmentTable,
        ),
      ],
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.auto_fix_high_outlined));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('AI Styling'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LoadingOverlay), findsOneWidget);
    expect(find.text('TEMPERATURE'), findsNothing);

    release.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(LoadingOverlay), findsNothing);
    expect(find.text('TEMPERATURE'), findsOneWidget);
  });

  testWidgets(
    'create mode shows the app-bar menu and an empty Your Outfit row',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();

      expect(find.byIcon(Icons.auto_fix_high_outlined), findsOneWidget);
      expect(find.text('Reference Look'), findsNothing);
      expect(find.text('OUTFIT ITEMS'), findsNothing);
      expect(find.text('Add Garment'), findsOneWidget);

      // Always shown; with nothing picked, a tap lists every core item.
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Missing Items'), findsOneWidget);
      for (final label in ['Top', 'Bottom', 'Shoes']) {
        expect(find.widgetWithText(CategoryTag, label), findsOneWidget);
      }
    },
  );

  testWidgets('tapping Create Outfit without Shoes names only Shoes, and '
      'Add Garment opens the Shoes tab', (tester) async {
    useTallSurface(tester);
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return jsonResponse(envelope(null), status: 500);
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [closet[0], closet[1]], // Top + Bottom, no Shoes
        ),
        overrides: closetOverride(),
      );
      await tester.pump();

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Missing Items'), findsOneWidget);
      expect(find.widgetWithText(CategoryTag, 'Shoes'), findsOneWidget);
      expect(find.byType(CategoryTag), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AppDialog),
          matching: find.text('Add Garment'),
        ),
      );
      await tester.pumpAndSettle();
      final picker = tester.widget<SelectGarmentPage>(
        find.byType(SelectGarmentPage),
      );
      expect(picker.category, GarmentCategory.shoes);
    }, () => client);

    expect(requests, isEmpty, reason: 'no render without the core items');
  });

  testWidgets("Add Garment's picker leaves hidden garments out", (
    tester,
  ) async {
    useTallSurface(tester);
    final hidden = _garment(
      id: 4,
      category: GarmentCategory.shoes,
      name: 'Hidden Boots',
    ).copyWith(isHidden: true);
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [closet[0], closet[1]]),
      overrides: closetOverride([...closet, hidden]),
    );
    await tester.pump();

    await tester.tap(_addGarment());
    await tester.pumpAndSettle();
    final picker = tester.widget<SelectGarmentPage>(
      find.byType(SelectGarmentPage),
    );
    expect(picker.garments.map((g) => g.id), [3]);
  });

  testWidgets('Create Outfit appears once Top, Bottom and Shoes are all set', (
    tester,
  ) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
      overrides: closetOverride(),
    );
    await tester.pump();
    expect(
      find.widgetWithText(BottomActionButton, 'Create Outfit'),
      findsOneWidget,
    );
  });

  testWidgets('the app-bar menu offers AI Styling and Match a Look', (
    tester,
  ) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      const CreateOutfitPage(),
      overrides: closetOverride(),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 6)); // weather lookup settles
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.auto_fix_high_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(PickerSheetHeader), findsNothing);
    final aiStyling = find.text('AI Styling');
    expect(aiStyling, findsOneWidget);
    expect(find.text('Match a Look'), findsOneWidget);

    await tester.tap(aiStyling);
    await tester.pumpAndSettle();
    expect(find.text('Match a Look'), findsNothing);
    expect(find.text('TEMPERATURE'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('turning the try-on off while a row shows Adjust closes it '
      'cleanly', (tester) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
      overrides: closetOverride(),
    );
    await tester.pump();
    await tester.pump();
    final rows = find.byType(SwipeActionCard);
    final withAdjust = rows.evaluate().toList().indexWhere(
      (e) => (e.widget as SwipeActionCard).leadingActions.isNotEmpty,
    );
    expect(withAdjust, isNot(-1));
    await tester.drag(rows.at(withAdjust), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.tune), findsOneWidget);

    await tester.tap(find.byType(CupertinoSwitch));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.tune), findsNothing);
    for (final d in tester.widgetList<Divider>(
      find.descendant(
        of: find.byType(OutfitGarmentList),
        matching: find.byType(Divider),
      ),
    )) {
      expect(d.color, isNot(Colors.transparent));
    }
  });

  testWidgets('picked garments share one card, split by hairlines', (
    tester,
  ) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
      overrides: closetOverride(),
    );
    await tester.pump();
    final list = find.byType(OutfitGarmentList);
    expect(list, findsOneWidget);
    expect(find.text('Add Garment'), findsNothing);
    expect(
      find.descendant(of: list, matching: find.text('Selected Items')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: list, matching: find.byType(OutfitGarmentRow)),
      findsNWidgets(3),
    );
    // The Add action's tap box sits 4 from the card's right edge.
    final add = find.descendant(
      of: list,
      matching: find.byType(TextActionButton),
    );
    expect(tester.getRect(list).right - tester.getRect(add).right, 4);
    final dividers = find.descendant(of: list, matching: find.byType(Divider));
    // Only between rows: none under the header or after the last row.
    expect(dividers, findsNWidgets(2));
    List<bool> shown() => [
      for (final d in tester.widgetList<Divider>(dividers))
        d.color != Colors.transparent,
    ];
    expect(shown(), [true, true]);

    // Sliding a row hides the hairlines on both sides of it.
    final middle = find.descendant(
      of: list,
      matching: find.byType(SwipeActionCard),
    );
    await tester.drag(middle.at(1), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(shown(), [false, false]);

    // Closing it brings them back.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(shown(), [true, true]);

    // A slid last row hides only the hairline above it.
    await tester.drag(middle.at(2), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(shown(), [true, false]);
  });

  group('Manual mode', () {
    Future<void> openManual(WidgetTester tester) async {
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
        overrides: closetOverride(),
      );
      await tester.pump();
      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pump();
    }

    testWidgets('an already-read "off" shows Manual from the first frame', (
      tester,
    ) async {
      await GenerateTryOnPreference.write(false);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
        overrides: closetOverride(),
      );
      expect(
        tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value,
        isFalse,
      );
      expect(find.byType(OutfitBackgroundField), findsNothing);
    });

    testWidgets('the switch is remembered for the next Create Outfit', (
      tester,
    ) async {
      await openManual(tester);
      await tester.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('create_outfit_generate_try_on'), isFalse);

      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
        overrides: closetOverride(),
      );
      await tester.pump();
      await tester.pump();
      expect(
        tester.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value,
        isFalse,
      );
      expect(find.byType(OutfitBackgroundField), findsNothing);
    });

    testWidgets('hides the background and the adjust action, keeps the lock', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
        overrides: closetOverride(),
      );
      await tester.pump();
      expect(find.byType(OutfitBackgroundField), findsOneWidget);

      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pump();
      expect(find.byType(OutfitBackgroundField), findsNothing);
      final rows = tester.widgetList<SwipeActionCard>(
        find.byType(SwipeActionCard),
      );
      expect(rows, isNotEmpty);
      for (final row in rows) {
        expect(row.leadingActions, isEmpty);
        expect(row.actions.map((a) => a.icon), contains(Icons.delete_outline));
        expect(row.actions, hasLength(2));
      }
    });

    testWidgets('without a virtual model, Manual still creates; AI asks for '
        'the model and sends nothing', (tester) async {
      useTallSurface(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (path.endsWith('/outfit/42/manual')) {
          return jsonResponse(
            envelope({
              'outfit_id': 8,
              'group_id': 42,
              'status': 'completed',
              'garment_ids': [1, 2, 3],
            }),
          );
        }
        return jsonResponse(envelope({'items': []}));
      });
      const noModel = ProfileData(profile: UserProfile(name: 'New User'));

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
          overrides: closetOverride(null, null, noModel),
        );
        await tester.pump();

        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('Create your virtual model first'), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          requests.where(
            (r) => r.method == 'POST' && r.url.path.contains('/outfit'),
          ),
          isEmpty,
        );

        await tester.tap(find.byType(CupertinoSwitch));
        await tester.pump();
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }, () => client);

      expect(
        requests.where((r) => r.url.path.endsWith('/manual')),
        hasLength(1),
      );
      expect(find.byType(OutfitDetailsPage), findsOneWidget);
    });

    testWidgets(
      'Create saves without a try-on and opens it, nothing rendered',
      (tester) async {
        useTallSurface(tester);
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          final path = request.url.path;
          if (request.method == 'POST' && path.endsWith('/outfit')) {
            return jsonResponse(envelope({'group_id': 41}));
          }
          if (path.endsWith('/outfit/41/manual')) {
            return jsonResponse(
              envelope({
                'outfit_id': 7,
                'group_id': 41,
                'status': 'completed',
                'result_image_url': null,
                'garment_ids': [1, 2, 3],
              }),
            );
          }
          return jsonResponse(envelope({'items': []}));
        });

        await http.runWithClient(() async {
          await openManual(tester);
          await tester.tap(
            find.widgetWithText(BottomActionButton, 'Create Outfit'),
          );
          await tester.pump();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
        }, () => client);

        final manual = requests.singleWhere(
          (r) => r.url.path.endsWith('/manual'),
        );
        expect(jsonDecode(manual.body), {
          'garment_ids': [1, 2, 3],
          'is_favorite': false,
        });
        expect(
          requests.where((r) => r.url.path.endsWith('/generate')),
          isEmpty,
        );
        expect(find.byType(OutfitDetailsPage), findsOneWidget);
        expect(find.byType(GarmentCollage), findsOneWidget);
      },
    );

    testWidgets('an outfit saved after the user left still refreshes '
        'Outfits', (tester) async {
      useTallSurface(tester);
      final reply = Completer<http.Response>();
      final listReads = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 41}));
        }
        if (path.endsWith('/outfit/41/manual')) return reply.future;
        if (request.method == 'GET' && path.endsWith('/outfit')) {
          listReads.add(path);
        }
        return jsonResponse(envelope({'items': []}));
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreateOutfitPage(
                      initialGarments: [closet[0], closet[1], closet[2]],
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
          overrides: closetOverride(),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CupertinoSwitch));
        await tester.pump();
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump();

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CreateOutfitPage), findsNothing);
        final readsBefore = listReads.length;

        reply.complete(
          jsonResponse(
            envelope({
              'outfit_id': 7,
              'group_id': 41,
              'status': 'completed',
              'garment_ids': [1, 2, 3],
            }),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(listReads.length, greaterThan(readsBefore));
      }, () => client);
    });
  });

  testWidgets(
    'Create Outfit renders exactly the picks, with no AI fill-in step',
    (tester) async {
      useTallSurface(tester);
      final requests = <http.Request>[];
      // Fail every call so the flow stops right after the render request.
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse(envelope(null), status: 500);
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
          overrides: closetOverride(),
        );
        await tester.pump();
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();
      }, () => client);

      expect(requests, isNotEmpty);
      expect(
        requests.where((r) => r.url.path.endsWith('/outfit/advice')),
        isEmpty,
      );
    },
  );

  testWidgets(
    'a manually added garment is locked by default; removing it clears the lock',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tee'));
      await tester.pumpAndSettle();

      expect(_lockedCount(tester), 1);

      await _revealSwipeActions(tester, 'Tee');
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Tee'), findsNothing);
      expect(_lockedCount(tester), 0);
    },
  );

  testWidgets(
    'swiping left shows lock beside remove; right shows adjust-details',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tee'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.tune), findsNothing);

      await tester.drag(find.text('Tee'), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      expect(find.byIcon(Icons.tune), findsNothing);
      expect(
        tester.getRect(find.byIcon(Icons.lock_outline)).left,
        lessThan(tester.getRect(find.byIcon(Icons.delete_outline)).left),
      );
      // A tap on the open row closes it.
      await tester.tap(find.text('Tee'), warnIfMissed: false);
      await tester.pumpAndSettle();

      await _revealAdjustAction(tester, 'Tee');
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.tune), findsNothing);
      // The sheet lists only this garment's adjustments, Default selected.
      expect(find.text('Sleeves'), findsOneWidget);
      expect(find.text('Hem'), findsNothing);
      expect(_chipSelected(tester, 'Default'), isTrue);
    },
  );

  testWidgets('a garment with no applicable adjustment has no adjust action', (
    tester,
  ) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [closet[1]]),
      overrides: closetOverride(),
    );
    await tester.pump();

    await _revealAdjustAction(tester, 'Jeans');
    expect(find.byIcon(Icons.tune), findsNothing);
  });

  testWidgets('a hem pick made before the bottom waits for one', (
    tester,
  ) async {
    useTallSurface(tester);
    final tee = _garment(
      id: 11,
      category: GarmentCategory.top,
      name: 'Shirt',
      adjustmentOptions: const ['hem'],
    );
    final pants = _garment(
      id: 12,
      category: GarmentCategory.bottom,
      name: 'Chinos',
    );
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [tee]),
      overrides: closetOverride([tee, pants]),
    );
    await tester.pump();

    Future<void> addChinos() async {
      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chinos'));
      await tester.pumpAndSettle();
    }

    // No bottom yet: offered, with a note, and the pick isn't counted.
    await _revealAdjustAction(tester, 'Shirt');
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Hem'), findsOneWidget);
    // No note for a hem waiting on a bottom.
    expect(_sheetNotes(tester), isEmpty);
    await _tapSheetOption(tester, 'Tucked');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Hem: Tucked'), findsNothing);

    await addChinos();
    expect(find.text('Hem: Tucked'), findsOneWidget);

    // Kept while the bottom is out, so it applies again once one is back.
    await _revealSwipeActions(tester, 'Chinos');
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.text('Hem: Tucked'), findsNothing);
    await addChinos();
    expect(find.text('Hem: Tucked'), findsOneWidget);

    await _revealAdjustAction(tester, 'Shirt');
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(_sheetNotes(tester), isEmpty);
  });

  group('boots_pants applies only with long trousers', () {
    final boots = _garment(
      id: 21,
      category: GarmentCategory.shoes,
      name: 'Boots',
      adjustmentOptions: const ['boots_pants'],
    );

    // Always offered; without long trousers the sheet says it won't apply.
    Future<bool> applies(WidgetTester tester, Garment bottom) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [boots, bottom]),
        overrides: closetOverride([boots, bottom]),
      );
      await tester.pump();
      await _revealAdjustAction(tester, 'Boots');
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pumpAndSettle();
      expect(find.text('Boots & pants'), findsOneWidget);
      return find
          .text('Applies when worn with long trousers.')
          .evaluate()
          .isEmpty;
    }

    for (final (label, bottom, expected) in [
      (
        'Nine-length trousers',
        _garment(
          id: 22,
          category: GarmentCategory.bottom,
          name: 'Pants',
          cropLength: 'Nine-length',
        ),
        true,
      ),
      (
        'trousers with no length set',
        _garment(id: 22, category: GarmentCategory.bottom, name: 'Pants'),
        true,
      ),
      (
        'Seven-length trousers',
        _garment(
          id: 22,
          category: GarmentCategory.bottom,
          name: 'Pants',
          cropLength: 'Seven-length',
        ),
        false,
      ),
      (
        'a full-length skirt',
        _garment(
          id: 22,
          category: GarmentCategory.bottom,
          name: 'Pants',
          subCategory: 'Maxi Skirt',
          cropLength: 'Full-length',
        ),
        false,
      ),
    ]) {
      testWidgets('$label → $expected', (tester) async {
        expect(await applies(tester, bottom), expected);
      });
    }
  });

  testWidgets('cuffing the pants drops an earlier "tucked into boots" pick', (
    tester,
  ) async {
    useTallSurface(tester);
    final boots = _garment(
      id: 21,
      category: GarmentCategory.shoes,
      name: 'Boots',
      adjustmentOptions: const ['boots_pants'],
    );
    final jeans = _garment(
      id: 22,
      category: GarmentCategory.bottom,
      name: 'Straight Jeans',
      adjustmentOptions: const ['pant_cuff'],
    );
    final top = closet[0];
    final generateBodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 9}));
      }
      if (request.url.path.endsWith('/generate')) {
        generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return jsonResponse(envelope(null), status: 400);
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [top, jeans, boots]),
        overrides: closetOverride([top, jeans, boots]),
      );
      await tester.pump();

      await _pickAdjustment(tester, 'Boots', 'Tucked in');
      await _pickAdjustment(tester, 'Straight Jeans', 'Cuffed');
      expect(find.text('Pant hem: Cuffed'), findsOneWidget);
      expect(find.text('Boots & pants: Tucked in'), findsNothing);

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }, () => client);

    expect(generateBodies.single['garment_adjustments'], [
      {
        'garment_id': 22,
        'adjustments': {'pant_cuff': 2},
      },
    ]);
  });

  group('while the adjustment table is still loading', () {
    late Completer<Map<String, AdjustmentDefinition>> table;
    var fetches = 0;

    // Built inside the test body: a Completer made in setUp lives outside
    // the widget test's fake-async zone, and pumping never delivers it.
    List<Override> slowTable() {
      table = Completer();
      fetches = 0;
      return [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier(closet, refreshReseeds: true),
        ),
        adjustmentOptionsProvider.overrideWith((ref, _) {
          fetches++;
          return table.future;
        }),
      ];
    }

    testWidgets('a garment removed meanwhile gets no sheet', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: closet),
        overrides: slowTable(),
      );
      await tester.pump();

      await _revealAdjustAction(tester, 'Tee');
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump();
      await _revealSwipeActions(tester, 'Tee');
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Tee'), findsNothing);

      table.complete(_adjustmentTable);
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('a double tap opens one sheet', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: closet),
        overrides: slowTable(),
      );
      await tester.pump();

      await _revealAdjustAction(tester, 'Tee');
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump();
      if (find.byIcon(Icons.tune).evaluate().isEmpty) {
        await _revealAdjustAction(tester, 'Tee');
      }
      await tester.tap(find.byIcon(Icons.tune), warnIfMissed: false);
      await tester.pump();

      table.complete(_adjustmentTable);
      await tester.pumpAndSettle();
      expect(find.text('Sleeves'), findsOneWidget);
      expect(fetches, 1);
    });

    testWidgets('a count until the table is in, then the option labels', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: closet,
          targetGroupId: 40,
          initialAdjustments: const {
            1: {'sleeve': 2},
          },
        ),
        overrides: slowTable(),
      );
      await tester.pump();
      expect(find.text('1 adjustment'), findsOneWidget);

      table.complete(_adjustmentTable);
      await tester.pumpAndSettle();
      expect(find.text('1 adjustment'), findsNothing);
      expect(find.text('Sleeves: Rolled'), findsOneWidget);
    });

    testWidgets('a pick the table has no label for still shows, as a count', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: closet,
          targetGroupId: 40,
          initialAdjustments: const {
            1: {'sleeve': 2},
          },
        ),
        overrides: slowTable(),
      );
      await tester.pump();

      // The sleeve's option has no label: no blank tag, a count instead.
      table.complete({
        'sleeve': _def('sleeve', 'Sleeves', {1: 'Natural', 2: ''}),
      });
      await tester.pumpAndSettle();
      expect(find.text('1 adjustment'), findsOneWidget);
      expect(find.text('Sleeves: '), findsNothing);
    });

    testWidgets("a table without this garment's keys says so", (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: closet),
        overrides: slowTable(),
      );
      await tester.pump();

      await _revealAdjustAction(tester, 'Tee');
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump();
      table.complete(const {});
      await tester.pumpAndSettle();

      expect(
        find.text('There’s nothing to adjust on this item yet.'),
        findsOneWidget,
      );
      expect(find.byType(BottomSheet), findsNothing);
    });
  });

  testWidgets('a jacket keeps "fully closed" when a top joins', (tester) async {
    useTallSurface(tester);
    final jacket = _garment(
      id: 51,
      category: GarmentCategory.outer,
      name: 'Denim Jacket',
      adjustmentOptions: const ['zipper'],
    );
    final pool = [...closet, jacket];
    final generateBodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 9}));
      }
      if (request.url.path.endsWith('/generate')) {
        generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return jsonResponse(envelope(null), status: 400);
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [jacket, closet[1], closet[2]]),
        overrides: closetOverride(pool),
      );
      await tester.pump();

      await _pickAdjustment(tester, 'Denim Jacket', 'Zipped');
      expect(find.text('Jacket zipper: Zipped'), findsOneWidget);

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tee'));
      await tester.pumpAndSettle();
      expect(find.text('Jacket zipper: Zipped'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }, () => client);

    expect(generateBodies, hasLength(1));
    expect(generateBodies.single['garment_adjustments'], [
      {
        'garment_id': 51,
        'adjustments': {'zipper': 1},
      },
    ]);
  });

  testWidgets('a key the loaded table lacks offers no adjust action', (
    tester,
  ) async {
    useTallSurface(tester);
    final cap = _garment(
      id: 41,
      category: GarmentCategory.accessory,
      name: 'Cap',
      adjustmentOptions: const ['cap'],
    );
    await pumpApp(
      tester,
      CreateOutfitPage(initialGarments: [cap]),
      overrides: closetOverride([cap]),
    );
    await tester.pump();

    await _revealAdjustAction(tester, 'Cap');
    expect(find.byIcon(Icons.tune), findsNothing);
  });

  testWidgets('Create Outfit sends only the explicit picks as '
      'garment_adjustments', (tester) async {
    useTallSurface(tester);
    final jacket = _garment(
      id: 31,
      category: GarmentCategory.outer,
      name: 'Jacket',
      adjustmentOptions: const ['zipper', 'sleeve'],
    );
    final pool = [...closet, jacket];
    final generateBodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 9}));
      }
      if (request.url.path.endsWith('/generate')) {
        generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return jsonResponse(envelope(null), status: 400);
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [...closet, jacket]),
        overrides: closetOverride(pool),
      );
      await tester.pump();

      await _pickAdjustment(tester, 'Jacket', 'Zipped');
      // Picked, then put back to Default: not sent at all.
      await _pickAdjustment(tester, 'Tee', 'Rolled');
      await _pickAdjustment(tester, 'Tee', 'Default');

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }, () => client);

    expect(generateBodies, hasLength(1));
    expect(generateBodies.single['garment_adjustments'], [
      {
        'garment_id': 31,
        'adjustments': {'zipper': 1},
      },
    ]);
  });

  testWidgets('Create Outfit with no picks omits garment_adjustments', (
    tester,
  ) async {
    useTallSurface(tester);
    final generateBodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'POST' && request.url.path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 9}));
      }
      if (request.url.path.endsWith('/generate')) {
        generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      }
      return jsonResponse(envelope(null), status: 400);
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: closet),
        overrides: closetOverride(),
      );
      await tester.pump();
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }, () => client);

    expect(generateBodies, hasLength(1));
    expect(generateBodies.single.containsKey('garment_adjustments'), isFalse);
  });

  testWidgets('swiping left reveals the lock, showing its current state, '
      'and tapping it toggles the lock', (tester) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      const CreateOutfitPage(),
      overrides: closetOverride(),
    );
    await tester.pump();

    await tester.tap(_addGarment());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tee'));
    await tester.pumpAndSettle();
    expect(_lockedCount(tester), 1);
    // The lock lives only behind the swipe.
    expect(find.byIcon(Icons.lock), findsNothing);
    expect(find.byIcon(Icons.delete_outline), findsNothing);

    await _revealSwipeActions(tester, 'Tee');
    expect(find.byIcon(Icons.lock_open), findsNothing);
    await tester.tap(find.byIcon(Icons.lock_outline));
    await tester.pumpAndSettle();
    expect(_lockedCount(tester), 0);
    expect(find.byIcon(Icons.delete_outline), findsNothing);

    await _revealSwipeActions(tester, 'Tee');
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    await tester.tap(find.byIcon(Icons.lock_open));
    await tester.pumpAndSettle();
    expect(_lockedCount(tester), 1);
  });

  testWidgets(
    "the Finish Outfit card's temperature defaults to the band of today's "
    'high/low average',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: [
          ...closetOverride(),
          weatherProvider.overrideWith(_FakeWeather.new),
        ],
      );
      await tester.pumpAndSettle();
      await openAiStylingDialog(tester);

      // High 28 / low 18 → 23 (Mild), not the current reading (30, Hot).
      expect(find.text('Mild · 20–25°C'), findsOneWidget);
      expect(find.text('Hot · 29°C and above'), findsNothing);
    },
  );

  testWidgets(
    'the AI Styling dialog holds the temperature + style knobs and Done; '
    'Cancel discards its picks',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 6)); // weather lookup settles
      await tester.pumpAndSettle();

      expect(find.text('AI Styling'), findsNothing);
      expect(find.text('Let AI complete your outfit.'), findsNothing);
      expect(find.text('TEMPERATURE'), findsNothing);
      expect(find.text('Go'), findsNothing);

      await openAiStylingDialog(tester);
      await tester.pumpAndSettle();
      expect(find.text('OCCASION'), findsNothing);
      expect(find.text('TEMPERATURE'), findsOneWidget);
      expect(find.text('STYLE'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      // No weather: the temperature reads Auto too (nothing is sent).
      expect(find.text('Auto'), findsNWidgets(2));
      expect(find.textContaining('°C'), findsNothing);
      expect(
        tester.getRect(find.text('TEMPERATURE')).bottom,
        lessThan(tester.getRect(find.text('STYLE')).top),
      );

      await tester.tap(find.text('Auto').first);
      await tester.pumpAndSettle();
      for (final band in [
        'Freezing · Below 0°C',
        'Cold · 0–10°C',
        'Chilly · 10–15°C',
        'Cool · 15–20°C',
        'Mild · 20–25°C',
        'Warm · 25–29°C',
        'Hot · 29°C and above',
      ]) {
        expect(find.text(band), findsOneWidget);
      }
      await tester.tap(find.text('Cool · 15–20°C'));
      await tester.pumpAndSettle();
      expect(find.text('Cool · 15–20°C'), findsOneWidget);

      await tester.tap(find.text('Auto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Streetwear'));
      await tester.pumpAndSettle();
      expect(find.text('Streetwear'), findsOneWidget);
      expect(find.text('Auto'), findsNothing);
      expect(find.text('Cool · 15–20°C'), findsOneWidget);

      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pumpAndSettle();
      await openAiStylingDialog(tester);
      await tester.pumpAndSettle();
      expect(find.text('Auto'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Finish with AI applies the AI picks; a later run excludes them',
    (tester) async {
      useTallSurface(tester);
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return jsonResponse(
          envelope({
            'outfit_name': 'AI Pick',
            'selected_garment_ids': [1, 2, 3],
            'items': [
              {'garment_id': 1, 'role': 'top', 'order': 0, 'reason': null},
              {'garment_id': 2, 'role': 'bottom', 'order': 1, 'reason': null},
              {'garment_id': 3, 'role': 'shoes', 'order': 2, 'reason': null},
            ],
            'styling_tips': null,
            'reasoning': null,
          }),
        );
      });

      // Plain pumps after the tap: _completeWithAi's LoadingOverlay spinner
      // animates forever, so pumpAndSettle would time out.
      Future<void> runFinishWithAi() async {
        await runAiStyling(tester);
        await tester.pump();
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();
      }

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          const CreateOutfitPage(),
          overrides: closetOverride(),
        );
        await tester.pump();

        await runFinishWithAi();

        expect(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
          findsOneWidget,
        );
        expect(find.byType(SwipeActionCard), findsNWidgets(3));
        expect(_lockedCount(tester), 0);
        expect(requests, hasLength(1));
        final firstBody =
            jsonDecode(requests.single.body) as Map<String, dynamic>;
        expect(firstBody['exclude_garment_ids'], <int>[]);
        // "Auto" style leaves it to the backend.
        expect(firstBody.containsKey('style'), isFalse);
        expect(firstBody.containsKey('occasion'), isFalse);

        // A second run asks the AI to avoid repeating the first run's picks.
        await runFinishWithAi();
        expect(requests, hasLength(2));
        expect(
          jsonDecode(requests[1].body)['exclude_garment_ids'],
          unorderedEquals([1, 2, 3]),
        );
      }, () => client);
    },
  );

  testWidgets(
    'Finish with AI never replaces a locked garment, even when it suggests '
    'another piece for the same slot',
    (tester) async {
      useTallSurface(tester);
      final wardrobe = [
        _garment(
          id: 1,
          category: GarmentCategory.top,
          name: 'Tee',
          subCategory: 'T-shirt',
        ),
        _garment(
          id: 2,
          category: GarmentCategory.top,
          name: 'Polo',
          subCategory: 'Polo shirt',
        ),
        _garment(id: 3, category: GarmentCategory.bottom, name: 'Jeans'),
        _garment(id: 4, category: GarmentCategory.bottom, name: 'Chinos'),
        _garment(id: 5, category: GarmentCategory.shoes, name: 'Sneakers'),
      ];
      final client = MockClient(
        (request) async => jsonResponse(
          envelope({
            'selected_garment_ids': [1, 2, 3, 4, 5],
            'items': <Object?>[],
          }),
        ),
      );

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          const CreateOutfitPage(),
          overrides: closetOverride(wardrobe),
        );
        await tester.pump();
        // Manual picks are locked.
        for (final name in ['Tee', 'Jeans']) {
          await tester.tap(_addGarment());
          await tester.pumpAndSettle();
          await tester.tap(find.text(name));
          await tester.pumpAndSettle();
        }
        expect(_lockedCount(tester), 2);

        await runAiStyling(tester);
        await tester.pump();
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();

        expect(find.text('Tee'), findsOneWidget);
        expect(find.text('Jeans'), findsOneWidget);
        expect(find.text('Polo'), findsNothing);
        expect(find.text('Chinos'), findsNothing);
        expect(find.text('Sneakers'), findsOneWidget);
        expect(_lockedCount(tester), 2);
      }, () => client);
    },
  );

  testWidgets('Finish with AI surfaces an error when the request fails', (
    tester,
  ) async {
    useTallSurface(tester);
    final client = MockClient(
      (request) async => jsonResponse(envelope(null), status: 500),
    );

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();

      await runAiStyling(tester);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(
        find.text("Couldn't complete your outfit with AI — please try again."),
        findsOneWidget,
      );
    }, () => client);
  });

  testWidgets(
    'Add garment picker drops a full category and an already-worn accessory type',
    (tester) async {
      useTallSurface(tester);
      final wardrobe = [
        _garment(id: 1, category: GarmentCategory.top, name: 'Tee'),
        _garment(id: 2, category: GarmentCategory.bottom, name: 'Jeans'),
        _garment(id: 3, category: GarmentCategory.bottom, name: 'Chinos'),
        _garment(
          id: 4,
          category: GarmentCategory.accessory,
          name: 'Ray-Bans',
          subCategory: 'Sunglasses',
        ),
        _garment(
          id: 5,
          category: GarmentCategory.accessory,
          name: 'Wayfarers',
          subCategory: 'Sunglasses',
        ),
        _garment(
          id: 6,
          category: GarmentCategory.accessory,
          name: 'Beanie',
          subCategory: 'Beanie',
        ),
      ];
      await pumpApp(
        tester,
        CreateOutfitPage(
          // Wearing the Jeans (fills Bottom) and the Ray-Bans (sunglasses).
          initialGarments: [wardrobe[1], wardrobe[3]],
        ),
        overrides: closetOverride(wardrobe),
      );
      await tester.pump();

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();

      // Bottom slot is full → no Bottom tab, no other trousers offered.
      expect(find.text('Bottom'), findsNothing);
      expect(find.text('Chinos'), findsNothing);
      // Top is still open.
      expect(find.text('Top'), findsOneWidget);
      expect(find.text('Tee'), findsOneWidget);

      // On the Accessory tab: sunglasses are hidden, a fresh type isn't.
      await tester.tap(find.text('Accessory'));
      await tester.pumpAndSettle();
      expect(find.text('Beanie'), findsOneWidget);
      expect(find.text('Wayfarers'), findsNothing);
      expect(find.text('Ray-Bans'), findsNothing);
    },
  );

  testWidgets(
    'Add garment picker hides a base-layer alternative for the worn top '
    '(Polo shirt while wearing a T-shirt) the same way it hides an '
    'already-worn accessory type, but a genuine mid-layer piece still shows '
    'and stacks',
    (tester) async {
      useTallSurface(tester);
      final wardrobe = [
        _garment(
          id: 1,
          category: GarmentCategory.top,
          name: 'Tee',
          subCategory: 'T-shirt',
        ),
        _garment(
          id: 2,
          category: GarmentCategory.top,
          name: 'Polo',
          subCategory: 'Polo shirt',
        ),
        _garment(
          id: 3,
          category: GarmentCategory.top,
          name: 'Cardi',
          subCategory: 'Cardigan',
        ),
      ];
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [wardrobe[0]]),
        overrides: closetOverride(wardrobe),
      );
      await tester.pump();

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      expect(find.text('Polo'), findsNothing);
      expect(find.text('Cardi'), findsOneWidget);

      await tester.tap(find.text('Cardi'));
      await tester.pumpAndSettle();

      // A cardigan is a real mid layer — it stacks alongside the base top
      // rather than replacing it.
      expect(find.text('Tee'), findsOneWidget);
      expect(find.text('Cardi'), findsOneWidget);
      expect(find.text('Top · T-shirt'), findsOneWidget);
      expect(find.text('Top · Cardigan'), findsOneWidget);
    },
  );

  testWidgets(
    'swapping the worn top directly still offers its base-layer alternative, '
    'and picking it replaces the top rather than adding a mid layer',
    (tester) async {
      useTallSurface(tester);
      final wardrobe = [
        _garment(
          id: 1,
          category: GarmentCategory.top,
          name: 'Tee',
          subCategory: 'T-shirt',
        ),
        _garment(
          id: 2,
          category: GarmentCategory.top,
          name: 'Polo',
          subCategory: 'Polo shirt',
        ),
      ];
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [wardrobe[0]]),
        overrides: closetOverride(wardrobe),
      );
      await tester.pump();

      // Tapping the Top row itself (swap flow) re-admits its own
      // alternative, unlike the generic "Add garment" picker above.
      await tester.tap(find.text('Tee'));
      await tester.pumpAndSettle();
      expect(find.text('Polo'), findsOneWidget);

      await tester.tap(find.text('Polo'));
      await tester.pumpAndSettle();

      expect(find.text('Tee'), findsNothing);
      expect(find.text('Polo'), findsOneWidget);
      expect(find.text('Top · Polo shirt'), findsOneWidget);
    },
  );

  testWidgets(
    'the Background field opens a sheet of backgrounds; picking one closes '
    'it and updates the field',
    (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(),
      );
      await tester.pump();
      expect(find.text('Background'), findsOneWidget);
      expect(find.text('(OPTIONAL)'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Background')).dy,
        lessThan(tester.getTopLeft(find.text('Add Garment')).dy),
      );
      expect(find.byType(AppDivider), findsWidgets);
      expect(find.text('Fitting Room'), findsOneWidget);
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsNothing,
      );
      // Name only — no thumbnail in the field itself.
      expect(find.byType(AppImage), findsNothing);

      await tester.ensureVisible(find.text('Fitting Room'));
      await tester.tap(find.text('Fitting Room'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsOneWidget,
      );
      // Only the current background carries the checkmark.
      expect(find.byIcon(Icons.check), findsOneWidget);

      await tester.tap(find.text('Outdoor'));
      await tester.pump();
      await tester.tap(find.text('Tokyo Street 1'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsNothing,
      );
      expect(find.text('Tokyo Street 1'), findsOneWidget);
      expect(find.text('Fitting Room'), findsNothing);
    },
  );

  group('backgrounds from GET /backgrounds', () {
    Finder field() => find.byType(OutfitBackgroundField);

    Future<void> openSheet(WidgetTester tester) async {
      await tester.ensureVisible(field());
      await tester.tap(field());
      await tester.pumpAndSettle();
    }

    /// New-outfit flow: every generate body is kept, and generate answers
    /// [generateError] (a plain 400 by default) so the page stays put.
    MockClient backend(
      List<Map<String, dynamic>> generated, {
      Map<String, dynamic>? generateError,
    }) => MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'POST' && path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 9}));
      }
      if (path.endsWith('/generate')) {
        generated.add(jsonDecode(request.body) as Map<String, dynamic>);
        return generateError != null
            ? jsonResponse(generateError, status: 404)
            : jsonResponse(envelope(null), status: 400);
      }
      return jsonResponse(envelope({'items': []}));
    });

    Future<void> tapCreate(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    Future<void> dismissDialog(WidgetTester tester) async {
      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pumpAndSettle();
    }

    testWidgets('the sheet keeps the backend\'s order and names a '
        'background the app has no label for', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(
          null,
          () async => const [
            BackgroundOption(id: 0, name: 'default_fitting_room'),
            BackgroundOption(id: 8, name: 'coffeehouse'),
            BackgroundOption(id: 9, name: 'rooftop_garden'),
            BackgroundOption(id: 7, name: 'tokyo_street'),
          ],
        ),
      );
      await tester.pump();
      await openSheet(tester);

      double x(String label) => tester.getTopLeft(find.text(label)).dx;
      expect(x('Coffeehouse'), lessThan(x('Rooftop Garden')));
      expect(x('Rooftop Garden'), lessThan(x('Tokyo Street')));
    });

    testWidgets('the default is found by id, not position; without a pick it '
        'is sent as shown, a pick sends its id', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
          overrides: closetOverride(
            null,
            () async => const [
              BackgroundOption(id: 7, name: 'tokyo_street_1', label: 'Tokyo'),
              BackgroundOption(
                id: 0,
                name: 'default_fitting_room',
                label: 'Fitting Room',
              ),
            ],
          ),
        );
        await tester.pump();
        expect(
          find.descendant(of: field(), matching: find.text('Fitting Room')),
          findsOneWidget,
        );

        await tapCreate(tester);
        await dismissDialog(tester);

        await openSheet(tester);
        await tester.tap(find.text('Tokyo'));
        await tester.pumpAndSettle();
        await tapCreate(tester);
        await dismissDialog(tester);
      }, () => backend(generated));

      expect(generated, hasLength(2));
      expect(generated[0]['background_id'], 0);
      expect(generated[1]['background_id'], 7);
    });

    testWidgets('a version whose background is no longer listed starts on '
        'the default and counts it as unchanged', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [closet[0], closet[1], closet[2]],
          targetGroupId: 40,
          initialBackgroundId: 2,
        ),
        overrides: closetOverride(),
      );
      await tester.pump();
      expect(
        find.descendant(of: field(), matching: find.text('Fitting Room')),
        findsOneWidget,
      );

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Version'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing Changed Yet'), findsOneWidget);
    });

    testWidgets('a list that fails to load leaves the field empty; a tap '
        'says so and Retry opens the sheet', (tester) async {
      useTallSurface(tester);
      var loads = 0;
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(null, () async {
          if (loads++ == 0) throw Exception('offline');
          return _backgrounds;
        }),
      );
      await tester.pump();
      expect(find.text('Fitting Room'), findsNothing);

      await openSheet(tester);
      expect(
        find.text("Couldn't load the backgrounds. Please try again."),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsNothing,
      );

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsOneWidget,
      );
      expect(loads, 2);
    });

    testWidgets('the sheet opens on All, lists only the categories present, '
        'and switches tabs', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [closet[0], closet[1], closet[2]],
          targetGroupId: 40,
          initialBackgroundId: 7,
        ),
        overrides: closetOverride(),
      );
      await tester.pump();
      await openSheet(tester);

      expect(find.text('All'), findsOneWidget);
      expect(find.text('Indoor'), findsOneWidget);
      expect(find.text('Outdoor'), findsOneWidget);
      expect(find.text('Nature'), findsOneWidget);
      expect(find.text('Other'), findsNothing);
      // The tabs belong to the header: above its divider, not under it.
      final header = find.byType(PickerSheetHeader);
      expect(
        tester.getBottomLeft(find.text('Indoor')).dy,
        lessThan(
          tester
              .getTopLeft(
                find.descendant(of: header, matching: find.byType(AppDivider)),
              )
              .dy,
        ),
      );
      // Tokyo Street 1 also shows in the field under the sheet.
      expect(find.text('Tokyo Street 2'), findsOneWidget);
      expect(find.text('Coffeehouse'), findsOneWidget);

      await tester.tap(find.text('Nature'));
      await tester.pump();
      expect(find.text('Beach'), findsOneWidget);
      expect(find.text('Tokyo Street 2'), findsNothing);
    });

    testWidgets('a category the app doesn\'t know gets an Other tab', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(
          null,
          () async => [
            ..._backgrounds,
            BackgroundOption.fromJson(const {
              'id': 30,
              'name': 'space_station',
              'label': 'Space Station',
              'category': 'space',
            }),
          ],
        ),
      );
      await tester.pump();
      await openSheet(tester);

      await tester.scrollUntilVisible(
        find.text('Other'),
        200,
        scrollable: find.descendant(
          of: find.byType(ChipTabRow<BackgroundCategory?>),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text('Other'));
      await tester.pump();
      expect(find.text('Space Station'), findsOneWidget);
    });

    testWidgets('picking Beach sends its id', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: [closet[0], closet[1], closet[2]]),
          overrides: closetOverride(),
        );
        await tester.pump();
        await openSheet(tester);
        await tester.tap(find.text('Nature'));
        await tester.pump();
        await tester.tap(find.text('Beach'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: field(), matching: find.text('Beach')),
          findsOneWidget,
        );
        await tapCreate(tester);
        await dismissDialog(tester);
      }, () => backend(generated));

      expect(generated.single['background_id'], 20);
    });

    testWidgets('an empty list says so instead of opening an empty sheet', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(null, () async => const []),
      );
      await tester.pump();
      await openSheet(tester);

      expect(
        find.text("Couldn't load the backgrounds. Please try again."),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(PickerSheetHeader, 'Background'),
        findsNothing,
      );
    });

    testWidgets('after a reload fails, the picker still opens on the list '
        'already shown', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      var loads = 0;
      await http.runWithClient(
        () async {
          await pumpApp(
            tester,
            CreateOutfitPage(
              initialGarments: [closet[0], closet[1], closet[2]],
            ),
            overrides: closetOverride(null, () async {
              if (loads++ == 0) return _backgrounds;
              throw Exception('offline');
            }),
          );
          await tester.pump();
          // BACKGROUND_NOT_FOUND reloads the list, and the reload fails.
          await tapCreate(tester);
          await dismissDialog(tester);
          expect(loads, 2);

          await openSheet(tester);
          expect(
            find.widgetWithText(PickerSheetHeader, 'Background'),
            findsOneWidget,
          );
          expect(
            find.text("Couldn't load the backgrounds. Please try again."),
            findsNothing,
          );
        },
        () => backend(
          generated,
          generateError: {
            'success': false,
            'error_code': 'BACKGROUND_NOT_FOUND',
          },
        ),
      );
    });

    testWidgets('the field shows a spinner until the list arrives', (
      tester,
    ) async {
      useTallSurface(tester);
      final list = Completer<List<BackgroundOption>>();
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: closetOverride(null, () => list.future),
      );
      await tester.pump();
      expect(
        find.descendant(of: field(), matching: find.byType(AppSpinner)),
        findsOneWidget,
      );

      list.complete(_backgrounds);
      await tester.pump();
      await tester.pump();
      expect(
        find.descendant(of: field(), matching: find.byType(AppSpinner)),
        findsNothing,
      );
      expect(
        find.descendant(of: field(), matching: find.text('Fitting Room')),
        findsOneWidget,
      );
    });

    MockClient versionBackend(
      List<Map<String, dynamic>> generated, {
      Map<String, dynamic>? generateError,
    }) => MockClient((request) async {
      if (request.url.path.endsWith('/generate')) {
        generated.add(jsonDecode(request.body) as Map<String, dynamic>);
        return generateError != null
            ? jsonResponse(generateError, status: 404)
            : jsonResponse(envelope(null), status: 400);
      }
      return jsonResponse(envelope(null), status: 400);
    });

    Future<void> tapCreateVersion(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Version'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    testWidgets('a version still sends its source\'s background while the '
        'list is unavailable', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [closet[0], closet[1], closet[2]],
            targetGroupId: 40,
            initialBackgroundId: 7,
          ),
          overrides: closetOverride(
            null,
            () async => throw Exception('offline'),
          ),
        );
        await tester.pump();
        await _pickAdjustment(tester, 'Tee', 'Rolled');
        await tapCreateVersion(tester);
      }, () => versionBackend(generated));

      expect(generated.single['background_id'], 7);
    });

    testWidgets('a version background generate reports gone is not sent '
        'again, even before the reload lands', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      var loads = 0;
      await http.runWithClient(
        () async {
          await pumpApp(
            tester,
            CreateOutfitPage(
              initialGarments: [closet[0], closet[1], closet[2]],
              targetGroupId: 40,
              initialBackgroundId: 7,
            ),
            // The reload never lands, so the stale list (still holding
            // Tokyo Street) is all the page has.
            overrides: closetOverride(
              null,
              () => loads++ == 0
                  ? Future.value(_backgrounds)
                  : Completer<List<BackgroundOption>>().future,
            ),
          );
          await tester.pump();
          await _pickAdjustment(tester, 'Tee', 'Rolled');
          await tapCreateVersion(tester);
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pumpAndSettle();
          expect(
            find.descendant(of: field(), matching: find.text('Fitting Room')),
            findsOneWidget,
          );
          await tapCreateVersion(tester);
        },
        () => versionBackend(
          generated,
          generateError: {
            'success': false,
            'error_code': 'BACKGROUND_NOT_FOUND',
          },
        ),
      );

      // The second goes out on the Fitting Room the field now shows.
      expect(generated, hasLength(2));
      expect(generated[0]['background_id'], 7);
      expect(generated[1]['background_id'], 0);
    });

    testWidgets('BACKGROUND_NOT_FOUND says so, reloads the list and drops '
        'the pick', (tester) async {
      useTallSurface(tester);
      final generated = <Map<String, dynamic>>[];
      var loads = 0;
      await http.runWithClient(
        () async {
          await pumpApp(
            tester,
            CreateOutfitPage(
              initialGarments: [closet[0], closet[1], closet[2]],
            ),
            overrides: closetOverride(null, () async {
              loads++;
              return _backgrounds;
            }),
          );
          await tester.pump();
          await openSheet(tester);
          await tester.tap(find.text('Outdoor'));
          await tester.pump();
          await tester.tap(find.text('Tokyo Street 1'));
          await tester.pumpAndSettle();

          await tapCreate(tester);
          expect(
            find.text(
              'This background is no longer available. Please choose '
              'another one.',
            ),
            findsOneWidget,
          );
          await dismissDialog(tester);
        },
        () => backend(
          generated,
          generateError: {
            'success': false,
            'error_code': 'BACKGROUND_NOT_FOUND',
          },
        ),
      );

      expect(generated.single['background_id'], 7);
      expect(loads, 2);
      expect(
        find.descendant(of: field(), matching: find.text('Fitting Room')),
        findsOneWidget,
      );
    });
  });

  testWidgets('Stop Waiting asks first, then leaves; the render that lands '
      'afterwards is kept and refreshes Outfits', (tester) async {
    useTallSurface(tester);
    final pending = Completer<http.Response>();
    final deleted = <String>[];
    final outfitListFetches = <DateTime>[];
    final client = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/outfit')) {
        outfitListFetches.add(DateTime.now());
      }
      if (request.method == 'POST' && path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 42}));
      }
      if (request.method == 'POST' && path.endsWith('/generate')) {
        return pending.future;
      }
      if (request.method == 'DELETE') {
        deleted.add(path);
        return jsonResponse(envelope(null));
      }
      return jsonResponse(envelope({'items': []}));
    });

    await http.runWithClient(() async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateOutfitPage(initialGarments: closet),
              ),
            ),
            child: const Text('open'),
          ),
        ),
        overrides: closetOverride(closet),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      Finder dialogButton(String label) => find.descendant(
        of: find.byType(AppDialog),
        matching: find.text(label),
      );

      await tester.tap(find.text('Stop Waiting'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Stop Waiting?'), findsOneWidget);
      await tester.tap(dialogButton('Keep Waiting'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(CreateOutfitPage), findsOneWidget);

      await tester.tap(find.text('Stop Waiting'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(dialogButton('Stop Waiting'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CreateOutfitPage), findsNothing);
      final fetchesBeforeLanding = outfitListFetches.length;

      pending.complete(
        jsonResponse(
          envelope({
            'outfit_id': 99,
            'group_id': 42,
            'result_image_url': 'https://img.example/outfit.png',
            'garment_ids': [1, 2, 3],
          }),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(deleted, isEmpty, reason: 'a finished render is never discarded');
      expect(outfitListFetches.length, greaterThan(fetchesBeforeLanding));
    }, () => client);
  });

  group('remaining points', () {
    /// Renders a version (it pops back on success, so the message shows on
    /// the host page). [quotaReply] answers `GET /points`.
    Future<int> renderVersion(
      WidgetTester tester, {
      required bool succeed,
      http.Response Function()? quotaReply,
    }) async {
      useTallSurface(tester);
      var quotaReads = 0;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (isPointsSummaryPath(path)) {
          quotaReads++;
          return quotaReply?.call() ??
              jsonResponse(envelope(pointsSummaryJson()));
        }
        if (path.endsWith('/generate')) {
          return succeed
              ? jsonResponse(
                  envelope({
                    'outfit_id': 77,
                    'group_id': 40,
                    'result_image_url': '',
                    'garment_ids': [1, 2, 3],
                  }),
                )
              : jsonResponse({
                  'success': false,
                  'error_code': 'LOOK_GENERATION_FAILED',
                }, status: 500);
        }
        return jsonResponse(envelope(null), status: 404);
      });
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => Navigator.push<Outfit>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreateOutfitPage(
                      initialGarments: [closet[0], closet[1], closet[2]],
                      targetGroupId: 40,
                      initialBackgroundId: 7,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
          overrides: closetOverride(),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(BottomActionButton),
            matching: find.textContaining('left'),
          ),
          findsNothing,
          reason: 'no count on the button',
        );
        // A version identical to its source isn't rendered.
        await tester.ensureVisible(find.text('Tokyo Street 1'));
        await tester.tap(find.text('Tokyo Street 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Outdoor'));
        await tester.pump();
        await tester.tap(find.text('Paris Street 1'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Version'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
      }, () => client);
      return quotaReads;
    }

    testWidgets('a render that used a try-on is followed by the balance', (
      tester,
    ) async {
      final reads = await renderVersion(
        tester,
        succeed: true,
        quotaReply: () => jsonResponse(envelope(pointsSummaryJson(balance: 2))),
      );
      expect(reads, greaterThan(0));
      expect(find.byType(CreateOutfitPage), findsNothing);
      expect(find.text('2 points left'), findsOneWidget);
    });

    testWidgets('nothing after a failed render', (tester) async {
      await renderVersion(tester, succeed: false);
      expect(find.textContaining('points left'), findsNothing);
    });

    testWidgets('nothing when the balance can\'t be read', (tester) async {
      await renderVersion(
        tester,
        succeed: true,
        quotaReply: () =>
            jsonResponse({'success': false, 'message': 'x'}, status: 503),
      );
      expect(find.textContaining('points left'), findsNothing);
      expect(find.byType(CreateOutfitPage), findsNothing);
    });
  });

  group('try-on', () {
    Future<void> openFromRoute(WidgetTester tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateOutfitPage(initialGarments: closet),
              ),
            ),
            child: const Text('open'),
          ),
        ),
        overrides: closetOverride(closet),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder createButton() =>
        find.widgetWithText(BottomActionButton, 'Create Outfit');

    testWidgets('a rapid double tap sends one generate', (tester) async {
      useTallSurface(tester);
      final pending = Completer<http.Response>();
      var generates = 0;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          generates++;
          return pending.future;
        }
        return jsonResponse(envelope({'items': []}));
      });
      await http.runWithClient(() async {
        await openFromRoute(tester);
        await tester.tap(createButton());
        await tester.tap(createButton(), warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(generates, 1);
        pending.complete(jsonResponse(envelope(null), status: 500));
        await tester.pump(const Duration(seconds: 1));
      }, () => client);
    });

    testWidgets('a system back mid-render asks before leaving', (tester) async {
      useTallSurface(tester);
      final pending = Completer<http.Response>();
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          return pending.future;
        }
        return jsonResponse(envelope({'items': []}));
      });
      await http.runWithClient(() async {
        await openFromRoute(tester);
        await tester.tap(createButton());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Stop Waiting?'), findsOneWidget);
        expect(find.byType(CreateOutfitPage), findsOneWidget);

        await tester.tap(
          find.descendant(
            of: find.byType(AppDialog),
            matching: find.text('Keep Waiting'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(CreateOutfitPage), findsOneWidget);

        pending.complete(jsonResponse(envelope(null), status: 500));
        await tester.pump(const Duration(seconds: 1));
      }, () => client);
    });

    testWidgets('iOS: the edge swipe is held mid-render (Stop Waiting is the '
        'way out) and works again once it is done', (tester) async {
      useTallSurface(tester);
      final pending = Completer<http.Response>();
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          return pending.future;
        }
        return jsonResponse(envelope({'items': []}));
      });
      await http.runWithClient(() async {
        await openFromRoute(tester);
        await tester.tap(createButton());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        await tester.dragFrom(const Offset(2, 600), const Offset(600, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(CreateOutfitPage), findsOneWidget);
        expect(find.text('Stop Waiting?'), findsNothing);

        pending.complete(jsonResponse(envelope(null), status: 500));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.dragFrom(const Offset(2, 600), const Offset(600, 0));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(CreateOutfitPage), findsNothing);
      }, () => client);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('when status can\'t be checked, Create Outfit again asks '
        'first and sends nothing if declined', (tester) async {
      useTallSurface(tester);
      var generates = 0;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          generates++;
          throw TimeoutException('slow');
        }
        if (path.contains('/outfit/generations/')) {
          return jsonResponse({'success': false, 'message': 'x'}, status: 422);
        }
        if (path.endsWith('/outfit/42')) {
          return jsonResponse(
            envelope({'group_id': 42, 'outfits': <Object>[]}),
          );
        }
        return jsonResponse(envelope({'items': []}));
      });
      await http.runWithClient(() async {
        await openFromRoute(tester);
        await tester.tap(createButton());
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.text(
            "We couldn't confirm whether this try-on finished. If it did, "
            'it will appear in Outfits.',
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(createButton());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Try Again?'), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(generates, 1);
      }, () => client);
    });
  });

  testWidgets(
    'an accessory survives the round trip through Create Outfit and back',
    (tester) async {
      useTallSurface(tester);
      final wardrobe = [
        ...closet,
        _garment(
          id: 4,
          category: GarmentCategory.accessory,
          name: 'Ray-Bans',
          subCategory: 'Sunglasses',
        ),
      ];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          return jsonResponse(
            envelope({
              'outfit_id': 99,
              'group_id': 42,
              'result_image_url': 'https://img.example/outfit.png',
              'garment_ids': [1, 2, 3, 4],
            }),
          );
        }
        if (request.method == 'GET' && path.endsWith('/outfit/42')) {
          return jsonResponse(
            envelope({
              'outfits': [
                {
                  'outfit_id': 99,
                  'group_id': 42,
                  'result_image_url': 'https://img.example/outfit.png',
                  'garment_ids': [1, 2, 3, 4],
                },
              ],
              'cover_outfit_id': 99,
              'name': null,
            }),
          );
        }
        return jsonResponse(envelope({'items': []}));
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: wardrobe,
          ), // Top+Bottom+Shoes+Ray-Bans
          overrides: closetOverride(wardrobe),
        );
        await tester.pump();
        expect(find.text('Ray-Bans'), findsOneWidget);

        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        // Now on OutfitDetailsPage — back out and choose Save. Plain pumps:
        // the page's loading spinner animates forever.
        expect(find.byType(OutfitDetailsPage), findsOneWidget);
        await tester.tap(find.byType(ActionDiscButton).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.widgetWithText(ElevatedButton, 'Save'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Unrelated: the "Outfit saved" toast overflows under the test
        // font's wider metrics.
        tester.takeException();

        // The accessory picked before "Create Outfit" must survive.
        expect(find.byType(CreateOutfitPage), findsOneWidget);
        expect(find.text('Ray-Bans'), findsOneWidget);

        // Drain the toast's auto-dismiss timer before teardown.
        await tester.pump(const Duration(seconds: 3));
      }, () => client);
    },
  );

  testWidgets(
    'returnAfterSave (Home\'s checklist): saving the new outfit pops true '
    'straight back instead of staying on Create Outfit',
    (tester) async {
      useTallSurface(tester);
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 42}));
        }
        if (request.method == 'POST' && path.endsWith('/generate')) {
          return jsonResponse(
            envelope({
              'outfit_id': 99,
              'group_id': 42,
              'result_image_url': 'https://img.example/outfit.png',
              'garment_ids': [1, 2, 3],
            }),
          );
        }
        if (request.method == 'GET' && path.endsWith('/outfit/42')) {
          return jsonResponse(
            envelope({
              'outfits': [
                {
                  'outfit_id': 99,
                  'group_id': 42,
                  'result_image_url': 'https://img.example/outfit.png',
                  'garment_ids': [1, 2, 3],
                },
              ],
              'cover_outfit_id': 99,
              'name': null,
            }),
          );
        }
        return jsonResponse(envelope({'items': []}));
      });

      bool? result;
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreateOutfitPage(
                      initialGarments: closet,
                      returnAfterSave: true,
                    ),
                  ),
                );
              },
              child: const Text('home'),
            ),
          ),
          overrides: closetOverride(closet),
        );
        await tester.tap(find.text('home'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Outfit'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(OutfitDetailsPage), findsOneWidget);
        await tester.tap(find.byType(ActionDiscButton).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.widgetWithText(ElevatedButton, 'Save'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(CreateOutfitPage), findsNothing);
        expect(find.text('home'), findsOneWidget);
        expect(result, isTrue);
        expect(find.text('Outfit Saved'), findsNothing);
      }, () => client);
    },
  );

  group('tops (up to two, no fixed top / mid layer)', () {
    final tee = _garment(
      id: 11,
      category: GarmentCategory.top,
      name: 'Tee',
      subCategory: 'T-shirt',
    );
    final hoodie = _garment(
      id: 12,
      category: GarmentCategory.top,
      name: 'Hoodie',
      subCategory: 'Hoodie',
    );
    final cardi = _garment(
      id: 13,
      category: GarmentCategory.top,
      name: 'Cardi',
      subCategory: 'Cardigan',
    );
    final polo = _garment(
      id: 14,
      category: GarmentCategory.top,
      name: 'Polo',
      subCategory: 'Polo shirt',
    );
    final jeans = _garment(
      id: 15,
      category: GarmentCategory.bottom,
      name: 'Jeans',
    );
    final boots = _garment(
      id: 16,
      category: GarmentCategory.shoes,
      name: 'Boots',
    );

    Future<void> removeRow(WidgetTester tester, String name) async {
      await _revealSwipeActions(tester, name);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('removing the first of two tops still counts the other as '
        'the Top, so Create Version appears', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [hoodie, tee, jeans, boots],
          targetGroupId: 7,
        ),
        overrides: closetOverride([hoodie, tee, jeans, boots]),
      );
      await tester.pump();

      await removeRow(tester, 'Hoodie');

      expect(find.text('Hoodie'), findsNothing);
      expect(find.text('Top · T-shirt'), findsOneWidget);
      expect(
        find.widgetWithText(BottomActionButton, 'Create Version'),
        findsOneWidget,
      );

      // With no top left, Top is missing again.
      await removeRow(tester, 'Tee');
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Version'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Missing Items'), findsOneWidget);
      expect(find.widgetWithText(CategoryTag, 'Top'), findsOneWidget);
      expect(find.byType(CategoryTag), findsOneWidget);
    });

    testWidgets('after removing a top, Add Garment offers tops again', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [hoodie, tee]),
        overrides: closetOverride([hoodie, tee, cardi, jeans]),
      );
      await tester.pump();

      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      expect(find.text('Jeans'), findsOneWidget);
      expect(find.text('Cardi'), findsNothing, reason: 'two tops is the cap');
      Navigator.of(tester.element(find.byType(SelectGarmentPage))).pop();
      await tester.pumpAndSettle();

      await removeRow(tester, 'Hoodie');
      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cardi'));
      await tester.pumpAndSettle();

      expect(find.text('Top · T-shirt'), findsOneWidget);
      expect(find.text('Top · Cardigan'), findsOneWidget);
    });

    testWidgets('swapping the second top replaces only that one', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [tee, cardi]),
        overrides: closetOverride([tee, cardi, hoodie]),
      );
      await tester.pump();

      await tester.tap(find.text('Cardi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoodie'));
      await tester.pumpAndSettle();

      expect(find.text('Cardi'), findsNothing);
      expect(
        tester.getTopLeft(find.text('Tee')).dy,
        lessThan(tester.getTopLeft(find.text('Hoodie')).dy),
        reason: 'the swap keeps the row in place',
      );
    });

    testWidgets('Match a Look\'s top replaces the interchangeable worn top, '
        'keeps the other, and leaves with the reference look', (tester) async {
      useTallSurface(tester);
      final photo = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('match_look');
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 4, 4),
          Paint()..color = const Color(0xFF888888),
        );
        final image = await recorder.endRecording().toImage(4, 4);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('${dir.path}/look.png');
        await file.writeAsBytes(png!.buffer.asUint8List());
        return file.path;
      }))!;
      final sent = <String>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        sent.add('${request.method} $path');
        if (path.endsWith('/reference/init-upload')) {
          return jsonResponse(
            envelope({
              'upload_url': 'https://storage.example/look.jpg',
              'object_name': 'look.jpg',
            }),
          );
        }
        if (path.endsWith('/look.jpg')) return http.Response('', 200);
        if (path.endsWith('/match')) {
          return jsonResponse(
            envelope({
              'reference_id': 1,
              'roles': [
                {
                  'role': 'top',
                  'match_status': 'strong_match',
                  'selected_garment_id': polo.id,
                },
              ],
              'garments': [
                {
                  'id': polo.id,
                  'garment_id': polo.id,
                  'name': polo.name,
                  'category': 'Top',
                  'sub_category': polo.subCategory,
                },
              ],
            }),
          );
        }
        return jsonResponse(envelope(<String, dynamic>{}));
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [tee, cardi, jeans, boots],
            initialMatchALookImagePath: photo,
          ),
          overrides: closetOverride([tee, cardi, polo, jeans, boots]),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Match This Look'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        // The photo is read off the fake clock.
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }

        expect(find.text('Tee'), findsNothing);
        expect(find.text('Top · Polo shirt'), findsOneWidget);
        expect(find.text('Top · Cardigan'), findsOneWidget);
        expect(find.text('1 pieces matched'), findsOneWidget);

        // Changing the photo and backing out keeps the paid match.
        await tester.tap(find.byIcon(Icons.auto_fix_high_outlined));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Match a Look'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();
        expect(find.text('Top · Polo shirt'), findsOneWidget);
        expect(find.text('1 pieces matched'), findsOneWidget);
        expect(sent.where((r) => r.startsWith('DELETE')), isEmpty);

        await tester.tap(_removeReferenceLook());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Polo'), findsNothing);
        expect(find.text('Top · Cardigan'), findsOneWidget);
      }, () => client);
    });

    testWidgets('a Match a Look whose reply was lost offers Retry, which '
        'replays the same task instead of charging again', (tester) async {
      useTallSurface(tester);
      final photo = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('match_look');
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 4, 4),
          Paint()..color = const Color(0xFF888888),
        );
        final image = await recorder.endRecording().toImage(4, 4);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('${dir.path}/look.png');
        await file.writeAsBytes(png!.buffer.asUint8List());
        return file.path;
      }))!;
      final sent = <http.Request>[];
      var matchCalls = 0;
      final client = MockClient((request) async {
        sent.add(request);
        final path = request.url.path;
        if (path.endsWith('/reference/init-upload')) {
          return jsonResponse(
            envelope({
              'upload_url': 'https://storage.example/look.jpg',
              'object_name': 'look.jpg',
            }),
          );
        }
        if (path.endsWith('/look.jpg')) return http.Response('', 200);
        if (path.endsWith('/match')) {
          if (matchCalls++ == 0) throw http.ClientException('reset');
          return jsonResponse(
            envelope({
              'reference_id': 1,
              'roles': [
                {
                  'role': 'top',
                  'match_status': 'strong_match',
                  'selected_garment_id': polo.id,
                },
              ],
              'garments': [
                {
                  'id': polo.id,
                  'garment_id': polo.id,
                  'name': polo.name,
                  'category': 'Top',
                  'sub_category': polo.subCategory,
                },
              ],
            }),
          );
        }
        return jsonResponse(envelope(<String, dynamic>{}));
      });
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
      }

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [tee, cardi, jeans, boots],
            initialMatchALookImagePath: photo,
          ),
          overrides: closetOverride([tee, cardi, polo, jeans, boots]),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Match This Look'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await settle();

        expect(
          find.textContaining("couldn't confirm whether the AI analysis"),
          findsOneWidget,
        );
        expect(find.text('Top · Polo shirt'), findsNothing);
        await tester.tap(find.text('Retry'));
        await tester.pump();
        await settle();

        expect(find.text('Top · Polo shirt'), findsOneWidget);
        Iterable<http.Request> posts(String suffix) => sent.where(
          (r) => r.method == 'POST' && r.url.path.endsWith(suffix),
        );
        expect(posts('/reference/init-upload'), hasLength(1));
        expect(posts('/reference'), hasLength(1));
        final matches = posts('/match').toList();
        expect(matches, hasLength(2));
        expect(
          matches.map((r) => r.headers['Idempotency-Key']).toSet(),
          hasLength(1),
        );
      }, () => client);
    });

    testWidgets('a manual swap of a Match a Look pick is no longer counted '
        'as matched, and Remove Reference Look keeps it', (tester) async {
      useTallSurface(tester);
      final photo = (await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('match_look');
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 4, 4),
          Paint()..color = const Color(0xFF888888),
        );
        final image = await recorder.endRecording().toImage(4, 4);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('${dir.path}/look.png');
        await file.writeAsBytes(png!.buffer.asUint8List());
        return file.path;
      }))!;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/reference/init-upload')) {
          return jsonResponse(
            envelope({
              'upload_url': 'https://storage.example/look.jpg',
              'object_name': 'look.jpg',
            }),
          );
        }
        if (path.endsWith('/look.jpg')) return http.Response('', 200);
        if (path.endsWith('/match')) {
          return jsonResponse(
            envelope({
              'reference_id': 1,
              'roles': [
                {
                  'role': 'top',
                  'match_status': 'strong_match',
                  'selected_garment_id': polo.id,
                },
                {
                  'role': 'shoes',
                  'match_status': 'strong_match',
                  'selected_garment_id': boots.id,
                },
              ],
              'garments': [
                for (final g in [polo, boots])
                  {
                    'id': g.id,
                    'garment_id': g.id,
                    'name': g.name,
                    'category': g.category.apiValue,
                    'sub_category': g.subCategory,
                  },
              ],
            }),
          );
        }
        return jsonResponse(envelope(<String, dynamic>{}));
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [jeans],
            initialMatchALookImagePath: photo,
          ),
          overrides: closetOverride([tee, polo, jeans, boots]),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.tap(find.text('Match This Look'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(find.text('2 pieces matched'), findsOneWidget);
        // The reference look sits in the Selected Items card, above its title.
        final referenceLook = find.descendant(
          of: find.byType(OutfitGarmentList),
          matching: find.text('Reference Look'),
        );
        expect(referenceLook, findsOneWidget);
        expect(
          tester.getTopLeft(referenceLook).dy,
          lessThan(tester.getTopLeft(find.text('Selected Items')).dy),
        );

        // Swap the matched top for Tee by hand.
        await tester.tap(find.text('Polo'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tee'));
        await tester.pumpAndSettle();
        expect(find.text('1 pieces matched'), findsOneWidget);

        await tester.tap(_removeReferenceLook());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Tee'), findsOneWidget);
        expect(find.text('Jeans'), findsOneWidget);
        expect(find.text('Boots'), findsNothing);
      }, () => client);
    });
  });

  group('selection', () {
    Garment g(
      int id,
      GarmentCategory category,
      String name, [
      String sub = '',
    ]) => _garment(id: id, category: category, name: name, subCategory: sub);

    final tee = g(1, GarmentCategory.top, 'Tee', 'T-shirt');
    final cardi = g(5, GarmentCategory.top, 'Cardi', 'Cardigan');
    final hoodie = g(6, GarmentCategory.top, 'Hoodie', 'Hoodie');
    final jeans = g(2, GarmentCategory.bottom, 'Jeans');
    final chinos = g(4, GarmentCategory.bottom, 'Chinos');
    final sneakers = g(3, GarmentCategory.shoes, 'Sneakers');
    final coat = g(7, GarmentCategory.outer, 'Coat');
    final shades = g(11, GarmentCategory.accessory, 'Shades', 'Sunglasses');
    final watch = g(12, GarmentCategory.accessory, 'Watch', 'Watch');
    final belt = g(13, GarmentCategory.accessory, 'Belt', 'Belt');
    final scarf = g(14, GarmentCategory.accessory, 'Scarf', 'Scarf');
    final socks = g(15, GarmentCategory.socks, 'Socks', 'Socks');
    final cap = g(16, GarmentCategory.accessory, 'Cap', 'Cap');

    /// Generate answers 400, so the page stays put and every Create Outfit
    /// tap's `garment_ids` can be read.
    MockClient backend(
      List<List<int>> sent, {
      List<Map<String, dynamic>> advice = const [],
      List<Map<String, dynamic>>? adviceRequests,
    }) {
      var adviceCalls = 0;
      return MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 9}));
        }
        if (path.endsWith('/generate')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          sent.add([for (final id in body['garment_ids'] as List) id as int]);
          return jsonResponse(envelope(null), status: 400);
        }
        if (path.endsWith('/advice')) {
          adviceRequests?.add(jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse(envelope(advice[adviceCalls++]));
        }
        return jsonResponse(envelope({'items': []}));
      });
    }

    Future<void> tapCreate(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      // The failed render's dialog.
      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pumpAndSettle();
    }

    Future<void> runFinishWithAi(WidgetTester tester) async {
      await runAiStyling(tester);
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
    }

    Future<void> removeRow(WidgetTester tester, String name) async {
      await _revealSwipeActions(tester, name);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> addGarment(WidgetTester tester, String name) async {
      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    testWidgets('initial garments: tops, outer, bottom, one-piece and shoes, '
        'then accessories in the order given; extra tops and accessories '
        'beyond the caps are dropped', (tester) async {
      useTallSurface(tester);
      final sent = <List<int>>[];
      final pool = [
        shades, sneakers, cardi, jeans, coat, tee, watch, hoodie, //
        belt, scarf, socks,
      ];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: pool),
          overrides: closetOverride(pool),
        );
        await tester.pump();
        await tapCreate(tester);
      }, () => backend(sent));

      // Two tops (the first two given), then the single slots, then the
      // first four accessories / socks.
      expect(sent, [
        [5, 1, 7, 2, 3, 11, 12, 13, 14],
      ]);
    });

    testWidgets('accessories: removing one closes the gap, a swap keeps its '
        'place, and a removed one can be added again at the end', (
      tester,
    ) async {
      useTallSurface(tester);
      final sent = <List<int>>[];
      final pool = [tee, jeans, sneakers, shades, watch, belt, cap];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [tee, jeans, sneakers, shades, watch, belt],
          ),
          overrides: closetOverride(pool),
        );
        await tester.pump();

        await removeRow(tester, 'Watch');
        await tapCreate(tester);

        // Swap Shades for Cap in place.
        await tester.tap(find.text('Shades'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cap'));
        await tester.pumpAndSettle();
        await tapCreate(tester);

        await addGarment(tester, 'Watch');
        await tapCreate(tester);
      }, () => backend(sent));

      expect(sent, [
        [1, 2, 3, 11, 13],
        [1, 2, 3, 16, 13],
        [1, 2, 3, 16, 13, 12],
      ]);
    });

    testWidgets('a fifth accessory is not offered once four are worn, and is '
        'again after one is removed', (tester) async {
      useTallSurface(tester);
      final pool = [tee, jeans, sneakers, shades, watch, belt, scarf, cap];
      await pumpApp(
        tester,
        CreateOutfitPage(initialGarments: [tee, shades, watch, belt, scarf]),
        overrides: closetOverride(pool),
      );
      await tester.pump();

      // The picker shows one category tab at a time; a category with
      // nothing to offer has no tab.
      Finder accessoryTab() => find.descendant(
        of: find.byType(SelectGarmentPage),
        matching: find.text('Accessory'),
      );
      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      expect(accessoryTab(), findsNothing);
      Navigator.of(tester.element(find.byType(SelectGarmentPage))).pop();
      await tester.pumpAndSettle();

      await removeRow(tester, 'Belt');
      await tester.tap(_addGarment());
      await tester.pumpAndSettle();
      expect(accessoryTab(), findsOneWidget);
      await tester.tap(accessoryTab());
      await tester.pumpAndSettle();
      expect(find.text('Cap'), findsOneWidget);
      expect(find.text('Belt'), findsOneWidget);
    });

    testWidgets('Finish with AI: a manual pick stays locked and kept; AI picks '
        'are unlocked, fill accessories only up to four, and a re-run '
        'excludes every earlier AI suggestion — placed or not', (tester) async {
      useTallSurface(tester);
      final sent = <List<int>>[];
      final adviceRequests = <Map<String, dynamic>>[];
      final pool = [
        tee, jeans, chinos, sneakers, shades, watch, belt, scarf, socks, //
      ];
      // One client for the whole test: runWithClient calls its factory per
      // request, and the advice replies are served in turn.
      final client = backend(
        sent,
        adviceRequests: adviceRequests,
        advice: [
          {
            'selected_garment_ids': [1, 2, 3, 11, 12, 13, 14, 15],
            'items': <Object?>[],
          },
          {
            'selected_garment_ids': [1, 4, 3, 15],
            'items': <Object?>[],
          },
        ],
      );
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          const CreateOutfitPage(),
          overrides: closetOverride(pool),
        );
        await tester.pump();
        await addGarment(tester, 'Tee');
        expect(_lockedCount(tester), 1);

        await runFinishWithAi(tester);
        expect(_lockedCount(tester), 1);
        expect(find.text('Socks'), findsNothing, reason: 'over the cap');
        await tapCreate(tester);

        await runFinishWithAi(tester);
        await tapCreate(tester);
      }, () => client);

      expect(adviceRequests[0]['garment_ids'], [1]);
      expect(adviceRequests[0]['exclude_garment_ids'], <int>[]);
      expect(adviceRequests[1]['garment_ids'], [1]);
      expect(
        adviceRequests[1]['exclude_garment_ids'],
        unorderedEquals([2, 3, 11, 12, 13, 14, 15]),
      );
      expect(sent, [
        [1, 2, 3, 11, 12, 13, 14],
        // Unlocked picks are cleared before the new ones go in.
        [1, 4, 3, 15],
      ]);
    });

    testWidgets('Finish with AI: an adjustment pick on a garment it drops is '
        'forgotten; one on a garment it puts back is kept', (tester) async {
      useTallSurface(tester);
      final rollable = _garment(
        id: 1,
        category: GarmentCategory.top,
        name: 'Tee',
        subCategory: 'T-shirt',
        adjustmentOptions: const ['sleeve'],
      );
      final cuffable = _garment(
        id: 2,
        category: GarmentCategory.bottom,
        name: 'Jeans',
        adjustmentOptions: const ['pant_cuff'],
      );
      final pool = [rollable, cuffable, chinos, sneakers];
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'POST' && path.endsWith('/outfit')) {
          return jsonResponse(envelope({'group_id': 9}));
        }
        if (path.endsWith('/generate')) {
          bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse(envelope(null), status: 400);
        }
        if (path.endsWith('/advice')) {
          return jsonResponse(
            envelope({
              'selected_garment_ids': [1, 4, 3],
              'items': <Object?>[],
            }),
          );
        }
        return jsonResponse(envelope({'items': []}));
      });
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: [rollable, cuffable, sneakers]),
          overrides: closetOverride(pool),
        );
        await tester.pump();
        await _pickAdjustment(tester, 'Tee', 'Rolled');
        await _pickAdjustment(tester, 'Jeans', 'Cuffed');

        await runFinishWithAi(tester);
        expect(find.text('Jeans'), findsNothing);
        expect(find.text('Chinos'), findsOneWidget);

        await tapCreate(tester);
      }, () => client);

      expect(bodies.single['garment_ids'], [1, 4, 3]);
      expect(bodies.single['garment_adjustments'], [
        {
          'garment_id': 1,
          'adjustments': {'sleeve': 2},
        },
      ]);
    });
  });

  group('version mode (Outfit Details\' Add Version)', () {
    testWidgets('starts from the source version and only creates a '
        'Version once something changed', (tester) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [closet[0], closet[1], closet[2]],
          targetGroupId: 40,
          initialBackgroundId: 7,
        ),
        overrides: closetOverride(),
      );
      await tester.pump();

      expect(find.text('Add Version'), findsOneWidget);
      expect(find.byIcon(Icons.auto_fix_high_outlined), findsOneWidget);
      expect(find.text('Tokyo Street 1'), findsOneWidget);

      // Unchanged: the tap explains instead of re-rendering the source.
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Version'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing Changed Yet'), findsOneWidget);
      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pumpAndSettle();
      expect(find.text('Nothing Changed Yet'), findsNothing);

      await tester.ensureVisible(find.text('Tokyo Street 1'));
      await tester.tap(find.text('Tokyo Street 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Outdoor'));
      await tester.pump();
      await tester.tap(find.text('Paris Street 1'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(BottomActionButton, 'Create Version'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
        findsNothing,
      );
    });

    testWidgets('an adjustment pick alone counts as a change', (tester) async {
      useTallSurface(tester);
      final generateBodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/generate')) {
          generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        }
        return jsonResponse(envelope(null), status: 400);
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [closet[0], closet[1], closet[2]],
            targetGroupId: 40,
          ),
          overrides: closetOverride(),
        );
        await tester.pump();

        await _pickAdjustment(tester, 'Tee', 'Rolled');
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Version'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
      }, () => client);

      expect(find.text('Nothing Changed Yet'), findsNothing);
      expect(generateBodies, hasLength(1));
      expect(generateBodies.single['garment_adjustments'], [
        {
          'garment_id': 1,
          'adjustments': {'sleeve': 2},
        },
      ]);
    });

    testWidgets('starts from the source\'s adjustments; clearing one is a '
        'change', (tester) async {
      useTallSurface(tester);
      final generateBodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/generate')) {
          generateBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        }
        return jsonResponse(envelope(null), status: 400);
      });

      await http.runWithClient(() async {
        await pumpApp(
          tester,
          CreateOutfitPage(
            initialGarments: [closet[0], closet[1], closet[2]],
            targetGroupId: 40,
            initialAdjustments: const {
              1: {'sleeve': 2},
            },
          ),
          overrides: closetOverride(),
        );
        await tester.pump();

        expect(find.text('Sleeves: Rolled'), findsOneWidget);
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Version'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nothing Changed Yet'), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();

        await _pickAdjustment(tester, 'Tee', 'Default');
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Version'),
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
      }, () => client);

      expect(find.text('Nothing Changed Yet'), findsNothing);
      expect(generateBodies, hasLength(1));
      expect(generateBodies.single.containsKey('garment_adjustments'), isFalse);
    });

    testWidgets('a pick put back to Default is no change again', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        CreateOutfitPage(
          initialGarments: [closet[0], closet[1], closet[2]],
          targetGroupId: 40,
        ),
        overrides: closetOverride(),
      );
      await tester.pump();

      await _pickAdjustment(tester, 'Tee', 'Rolled');
      await _pickAdjustment(tester, 'Tee', 'Default');
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Version'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nothing Changed Yet'), findsOneWidget);
    });

    testWidgets('renders into the target group and pops the new version '
        'instead of opening it as a new outfit', (tester) async {
      useTallSurface(tester);
      final generateBodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/generate')) {
          generateBodies.add({
            'path': request.url.path,
            ...jsonDecode(request.body) as Map<String, dynamic>,
          });
          return jsonResponse(
            envelope({
              'outfit_id': 77,
              'group_id': 40,
              'result_image_url': '',
              'garment_ids': [1, 2, 3],
            }),
          );
        }
        return jsonResponse(envelope(null), status: 404);
      });

      Outfit? popped;
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  popped = await Navigator.push<Outfit>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateOutfitPage(
                        initialGarments: [closet[0], closet[1], closet[2]],
                        targetGroupId: 40,
                        initialBackgroundId: 7,
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
          overrides: closetOverride(),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Tokyo Street 1'));
        await tester.tap(find.text('Tokyo Street 1'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Outdoor'));
        await tester.pump();
        await tester.tap(find.text('Paris Street 1'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(BottomActionButton, 'Create Version'),
        );
        await tester.pumpAndSettle();
      }, () => client);

      expect(generateBodies, hasLength(1));
      expect(generateBodies.single['path'], endsWith('/outfit/40/generate'));
      expect(generateBodies.single['garment_ids'], [1, 2, 3]);
      expect(generateBodies.single['background_id'], 6);
      expect(find.byType(CreateOutfitPage), findsNothing);
      expect(find.byType(OutfitDetailsPage), findsNothing);
      expect(popped?.id, 77);
      expect(popped?.groupId, 40);
    });
  });
  group('Finish with AI Stop Waiting', () {
    final pool = [
      ...closet,
      _garment(id: 4, category: GarmentCategory.top, name: 'Polo'),
    ];

    Map<String, dynamic> advice(int topId) => {
      'outfit_name': 'AI Pick',
      'selected_garment_ids': [topId, 2, 3],
      'items': [
        {'garment_id': topId, 'role': 'top', 'order': 0, 'reason': null},
        {'garment_id': 2, 'role': 'bottom', 'order': 1, 'reason': null},
        {'garment_id': 3, 'role': 'shoes', 'order': 2, 'reason': null},
      ],
      'styling_tips': null,
      'reasoning': null,
    };

    // Each advice request's Idempotency-Key, in order.
    final keys = <String?>[];
    setUp(keys.clear);

    /// Each advice call waits on its own gate (completed with the top's
    /// id, or an error to throw), so a test decides the order replies land
    /// in.
    MockClient gatedClient(List<Completer<Object>> gates) {
      return MockClient((request) async {
        if (request.url.path.endsWith('/outfit/advice')) {
          keys.add(request.headers['Idempotency-Key']);
          final gate = Completer<Object>();
          gates.add(gate);
          final answer = await gate.future;
          if (answer is int) return jsonResponse(envelope(advice(answer)));
          if (answer is http.Response) return answer;
          throw answer;
        }
        return jsonResponse(envelope(null), status: 500);
      });
    }

    List<Override> overrides() => [
      ...closetOverride(pool),
      weatherProvider.overrideWith(_FakeWeather.new),
    ];

    Future<void> startFinishWithAi(WidgetTester tester) async {
      await runAiStyling(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> land(
      WidgetTester tester,
      Completer<Object> gate,
      Object answer,
    ) async {
      gate.complete(answer);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Finder overlay() => find.byType(LoadingOverlay);
    Finder inDialog(String text) =>
        find.descendant(of: find.byType(AppDialog), matching: find.text(text));

    /// The overlay's Stop Waiting, then the dialog's [choice].
    Future<void> stopWaiting(
      WidgetTester tester, {
      String choice = 'Stop Waiting',
    }) async {
      await tester.tap(find.text('Stop Waiting'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(inDialog('Stop waiting?'), findsOneWidget);
      expect(
        inDialog(
          'AI analysis may continue, and points may still be charged or '
          'refunded depending on the result.',
        ),
        findsOneWidget,
      );
      await tester.tap(inDialog(choice));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('Keep Waiting keeps the overlay and the request; its reply '
        'still fills in', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();
        await startFinishWithAi(tester);

        await stopWaiting(tester, choice: 'Keep Waiting');
        expect(find.byType(AppDialog), findsNothing);
        expect(overlay(), findsOneWidget);
        expect(gates, hasLength(1));

        await land(tester, gates.single, 4);
        expect(overlay(), findsNothing);
        expect(find.text('Polo'), findsOneWidget);
      }, () => gatedClient(gates));
    });

    testWidgets('Stop Waiting closes the overlay; a reply landing afterwards '
        'fills nothing in and sends nothing more', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();

        await startFinishWithAi(tester);
        expect(overlay(), findsOneWidget);
        expect(gates, hasLength(1));

        await stopWaiting(tester);
        expect(overlay(), findsNothing);

        await land(tester, gates.single, 1);
        expect(find.text('Tee'), findsNothing);
        expect(find.byType(SwipeActionCard), findsNothing);
        expect(find.byType(AppDialog), findsNothing);
        expect(gates, hasLength(1));
      }, () => gatedClient(gates));
    });

    testWidgets('a result landing while Stop Waiting is open closes the '
        'dialog and fills in', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();
        await startFinishWithAi(tester);

        await tester.tap(find.text('Stop Waiting'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(inDialog('Stop waiting?'), findsOneWidget);

        await land(tester, gates.single, 4);
        expect(find.byType(AppDialog), findsNothing);
        expect(overlay(), findsNothing);
        expect(find.text('Polo'), findsOneWidget);
      }, () => gatedClient(gates));
    });

    testWidgets('asking again with the same choices after Stop Waiting '
        'reuses its key; the stopped reply landing late overwrites '
        'nothing', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();

        await startFinishWithAi(tester);
        await stopWaiting(tester);

        // Restartable at once, without waiting for the stopped request.
        await startFinishWithAi(tester);
        expect(gates, hasLength(2));
        expect(keys[1], keys[0]);

        await land(tester, gates[1], 4);
        expect(overlay(), findsNothing);
        expect(find.text('Polo'), findsOneWidget);

        await land(tester, gates[0], 1);
        expect(find.text('Polo'), findsOneWidget);
        expect(find.text('Tee'), findsNothing);
      }, () => gatedClient(gates));
    });

    testWidgets('a new run after a shown result is a new operation with a '
        'new key', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();

        await startFinishWithAi(tester);
        await land(tester, gates[0], 1);
        await startFinishWithAi(tester);
        expect(gates, hasLength(2));
        expect(keys[0], isNotNull);
        expect(keys[1], isNot(keys[0]));
        await land(tester, gates[1], 4);
      }, () => gatedClient(gates));
    });

    testWidgets("a lost reply says the outcome is unknown (no failure, no "
        "refund claim); asking again reuses the key", (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();

        await startFinishWithAi(tester);
        await land(tester, gates[0], TimeoutException('lost'));
        expect(
          find.textContaining("couldn't confirm whether the AI analysis"),
          findsOneWidget,
        );
        expect(find.textContaining("Couldn't complete"), findsNothing);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await startFinishWithAi(tester);
        expect(gates, hasLength(2));
        expect(keys[1], keys[0]);
        await land(tester, gates[1], 4);
        expect(find.text('Polo'), findsOneWidget);
      }, () => gatedClient(gates));
    });

    testWidgets('a definitive failure ends the operation: asking again uses '
        'a new key', (tester) async {
      useTallSurface(tester);
      final gates = <Completer<Object>>[];
      await http.runWithClient(() async {
        await pumpApp(tester, const CreateOutfitPage(), overrides: overrides());
        await tester.pump();

        await startFinishWithAi(tester);
        await land(
          tester,
          gates[0],
          jsonResponse({
            'success': false,
            'message': 'expired',
            'data': null,
            'error_code': 'OUTFIT_ADVICE_EXPIRED',
          }, status: 504),
        );
        expect(
          find.text(
            "Couldn't complete your outfit with AI — please try again.",
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        // Nothing was resent on its own.
        expect(gates, hasLength(1));

        await startFinishWithAi(tester);
        expect(gates, hasLength(2));
        expect(keys[1], isNot(keys[0]));
        await land(tester, gates[1], 4);
      }, () => gatedClient(gates));
    });
  });

  // C1: a render whose session ends before its reply: the outcome is
  // unknown, not a failure, and the page that sent it has nothing to show.
  group('the session ending mid-render', () {
    final deletes = <String>[];
    setUp(deletes.clear);

    Future<void> startRender(
      WidgetTester tester,
      List<String> generates,
    ) async {
      useTallSurface(tester);
      await pumpApp(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => Navigator.push<Outfit>(
                context,
                MaterialPageRoute(
                  builder: (_) => CreateOutfitPage(
                    initialGarments: [closet[0], closet[1], closet[2]],
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        overrides: closetOverride(),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(BottomActionButton, 'Create Outfit'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(generates, hasLength(1));
    }

    MockClient heldClient(
      Completer<http.Response> reply,
      List<String> generates,
    ) => MockClient((request) async {
      final path = request.url.path;
      if (isPointsSummaryPath(path)) {
        return jsonResponse(envelope(pointsSummaryJson()));
      }
      if (request.method == 'POST' && path.endsWith('/outfit')) {
        return jsonResponse(envelope({'group_id': 40, 'type': 'general'}));
      }
      if (path.endsWith('/generate')) {
        generates.add(request.headers['Idempotency-Key'] ?? '');
        return reply.future;
      }
      if (request.method == 'DELETE') deletes.add(path);
      return jsonResponse(envelope(null), status: 404);
    });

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

    testWidgets('session expired: no "Failed to generate outfit" over '
        'Session Expired, the page stays, nothing is sent again', (
      tester,
    ) async {
      final reply = Completer<http.Response>();
      final generates = <String>[];
      await http.runWithClient(() async {
        await startRender(tester, generates);
        unawaited(
          AuthExpiredHandler.handle(
            tester.element(find.byType(CreateOutfitPage)),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('Session Expired'), findsOneWidget);

        reply.complete(
          jsonResponse(
            envelope({
              'outfit_id': 77,
              'group_id': 40,
              'result_image_url': '',
              'garment_ids': [1, 2, 3],
            }),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(seconds: 1));
        }

        final shown = {
          'failed': find.text('Failed to generate outfit').evaluate().length,
          'sessionExpired': find.text('Session Expired').evaluate().length,
          'page': find
              .byType(CreateOutfitPage, skipOffstage: false)
              .evaluate()
              .length,
          'overlay': find.byType(LoadingOverlay).evaluate().length,
          'generates': generates.length,
          'deletes': deletes.length,
        };
        await closeDialogs(tester);
        expect(shown, {
          'failed': 0,
          'sessionExpired': 1,
          'page': 1,
          'overlay': 0,
          'generates': 1,
          'deletes': 0,
        });
      }, () => heldClient(reply, generates));
    });
  });

  // C4-b: Finish with AI waits for the weather before its charged advice
  // call. Whatever session that wait ends in, the advice may only go out
  // under the session the run started in.
  group('Finish with AI and the session ending during the weather wait', () {
    late Completer<void> weatherGate;
    late Future<WeatherData> Function() weatherReply;
    late List<(String, Map<String, dynamic>)> advice;
    late Future<http.Response> Function() adviceReply;

    setUp(() {
      weatherReply = () async => _weatherData();
      advice = [];
      adviceReply = () async => jsonResponse(
        envelope({
          'selected_garment_ids': [1, 2, 3],
          'items': <Object?>[],
        }),
      );
    });

    String who(http.BaseRequest r) => switch (r.headers['Authorization']) {
      'Bearer fake-access-token' => 'A',
      'Bearer access-B' => 'B',
      final other => '$other',
    };

    MockClient client() => MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/auth/refresh')) return http.Response('{}', 401);
      if (isPointsSummaryPath(path)) {
        return jsonResponse(envelope(pointsSummaryJson()));
      }
      if (path.endsWith('/outfit/advice')) {
        advice.add((
          who(request),
          jsonDecode(request.body) as Map<String, dynamic>,
        ));
        return adviceReply();
      }
      return jsonResponse(envelope(null), status: 404);
    });

    Future<void> signInAsB() async {
      await clearSignedInSession();
      await AuthStorage.startSession(
        accessToken: 'access-B',
        refreshToken: 'refresh-B',
      );
    }

    Finder overlay() => find.byType(LoadingOverlay);
    final failed = find.text(
      "Couldn't complete your outfit with AI — please try again.",
    );

    /// Opens the page and taps Go; the run is left waiting for the weather.
    Future<void> start(WidgetTester tester) async {
      // Made in the test's fake-async zone, so releasing it runs on a pump.
      weatherGate = Completer<void>();
      useTallSurface(tester);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: [
          ...closetOverride(),
          weatherProvider.overrideWith(
            () => _HeldWeather(() async {
              await weatherGate.future;
              return weatherReply();
            }),
          ),
        ],
      );
      await tester.pump();
      await runAiStyling(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(overlay(), findsOneWidget);
      expect(advice, isEmpty);
    }

    Future<void> releaseWeather(WidgetTester tester) async {
      weatherGate.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
    }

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

    testWidgets('one session: the weather lands and the advice goes out as '
        'A with its temperature', (tester) async {
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);

        expect(advice.map((a) => a.$1), ['A']);
        expect(advice.single.$2['temperature_band'], 'mild');
        expect(advice.single.$2['temperature_c'], 23);
        expect(overlay(), findsNothing);
        expect(find.byType(SwipeActionCard), findsNWidgets(3));
      }, client);
    });

    testWidgets('a picked band goes out at once, without waiting for the '
        'weather', (tester) async {
      await http.runWithClient(() async {
        weatherGate = Completer<void>();
        useTallSurface(tester);
        await pumpApp(
          tester,
          const CreateOutfitPage(),
          overrides: [
            ...closetOverride(),
            weatherProvider.overrideWith(
              () => _HeldWeather(() async {
                await weatherGate.future;
                return weatherReply();
              }),
            ),
          ],
        );
        await tester.pump();
        await openAiStylingDialog(tester);
        await tester.tap(find.text('Auto').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Freezing · Below 0°C'));
        await tester.pumpAndSettle();
        await runAiStyling(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();

        expect(advice.map((a) => a.$1), ['A']);
        expect(advice.single.$2['temperature_band'], 'freezing');
        expect(advice.single.$2['temperature_c'], -1.5);
        weatherGate.complete();
      }, client);
    });

    testWidgets("B signs in while A's run waits for the weather: no advice "
        'is sent (or charged) as B', (tester) async {
      await http.runWithClient(() async {
        await start(tester);
        await signInAsB();
        await releaseWeather(tester);

        final shown = {
          'advice': advice.map((a) => a.$1).toList(),
          'overlay': overlay().evaluate().length,
          'filled': find.byType(SwipeActionCard).evaluate().length,
          'failed': failed.evaluate().length,
          'dialogs': find.byType(AppDialog).evaluate().length,
        };
        await closeDialogs(tester);
        expect(shown, {
          'advice': <String>[],
          'overlay': 0,
          'filled': 0,
          'failed': 0,
          'dialogs': 0,
        });
      }, client);
    });

    testWidgets('A only signs out while waiting: no advice is sent', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await start(tester);
        await clearSignedInSession();
        await releaseWeather(tester);

        final shown = {
          'advice': advice.length,
          'overlay': overlay().evaluate().length,
          'dialogs': find.byType(AppDialog).evaluate().length,
        };
        await closeDialogs(tester);
        expect(shown, {'advice': 0, 'overlay': 0, 'dialogs': 0});
      }, client);
    });

    testWidgets('the weather itself ends as a session change (its reply came '
        'after B signed in): no fallback advice as B', (tester) async {
      weatherReply = () async {
        await signInAsB();
        throw SessionChangedException();
      };
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);

        final shown = {
          'advice': advice.map((a) => a.$1).toList(),
          'overlay': overlay().evaluate().length,
          'failed': failed.evaluate().length,
        };
        await closeDialogs(tester);
        expect(shown, {'advice': <String>[], 'overlay': 0, 'failed': 0});
      }, client);
    });

    testWidgets('one session, the weather fails: the advice still goes out '
        'as A, leaving the temperature to the backend', (tester) async {
      // Not a retried error, so the provider fails at once.
      weatherReply = () async => throw Exception('no location');
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);

        expect(advice.map((a) => a.$1), ['A']);
        expect(advice.single.$2['temperature_c'], isNull);
        expect(advice.single.$2.containsKey('temperature_band'), isFalse);
        expect(overlay(), findsNothing);
        expect(find.byType(SwipeActionCard), findsNWidgets(3));
      }, client);
    });

    testWidgets('one session, the weather never answers: after its 5s limit '
        'the advice goes out as A', (tester) async {
      await http.runWithClient(() async {
        await start(tester);
        await tester.pump(const Duration(seconds: 6));
        await tester.pump();

        expect(advice.map((a) => a.$1), ['A']);
        expect(advice.single.$2['temperature_c'], isNull);
        expect(advice.single.$2.containsKey('temperature_band'), isFalse);
        expect(overlay(), findsNothing);
      }, client);
    });

    testWidgets("the advice' reply landing after B signed in fills nothing "
        'in (the withAuth contract)', (tester) async {
      final reply = Completer<http.Response>();
      adviceReply = () => reply.future;
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);
        expect(advice.map((a) => a.$1), ['A']);

        await signInAsB();
        reply.complete(
          jsonResponse(
            envelope({
              'selected_garment_ids': [1, 2, 3],
              'items': <Object?>[],
            }),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final shown = {
          'advice': advice.length,
          'overlay': overlay().evaluate().length,
          'filled': find.byType(SwipeActionCard).evaluate().length,
          'failed': failed.evaluate().length,
        };
        await closeDialogs(tester);
        expect(shown, {'advice': 1, 'overlay': 0, 'filled': 0, 'failed': 0});
      }, client);
    });

    testWidgets('one session, a 500: the error shows and Go works again', (
      tester,
    ) async {
      adviceReply = () async => jsonResponse(envelope(null), status: 500);
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);

        expect(failed, findsOneWidget);
        expect(overlay(), findsNothing);
        await closeDialogs(tester);

        adviceReply = () async => jsonResponse(
          envelope({
            'selected_garment_ids': [1, 2, 3],
            'items': <Object?>[],
          }),
        );
        await runAiStyling(tester);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();
        expect(advice.map((a) => a.$1), ['A', 'A']);
        expect(find.byType(SwipeActionCard), findsNWidgets(3));
      }, client);
    });

    testWidgets('one session, an unrecoverable 401: Session Expired, not the '
        'failure dialog', (tester) async {
      adviceReply = () async => http.Response('{}', 401);
      await http.runWithClient(() async {
        await start(tester);
        await releaseWeather(tester);
        await tester.pump();

        final shown = {
          'sessionExpired': find.text('Session Expired').evaluate().length,
          'failed': failed.evaluate().length,
        };
        await closeDialogs(tester);
        expect(shown, {'sessionExpired': 1, 'failed': 0});
        expect(overlay(), findsNothing);
      }, client);
    });
  });
}

class _FakeWeather extends WeatherNotifier {
  @override
  Future<WeatherData> build() async => WeatherData(
    location: 'Test City',
    temp: 30,
    high: 28,
    low: 18,
    condition: 'Clear',
    weeklyCodes: const [0],
    weeklyHighs: const [28],
    weeklyLows: const [18],
    timestamp: DateTime.now().millisecondsSinceEpoch,
  );
}

/// Swipes the outfit row showing [name] left until lock / remove show.
Future<void> _revealSwipeActions(WidgetTester tester, String name) async {
  await tester.drag(find.text(name), const Offset(-300, 0));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Opens [garment]'s Adjust Details sheet, taps [chip], then closes it.
Future<void> _pickAdjustment(
  WidgetTester tester,
  String garment,
  String chip,
) async {
  await _revealAdjustAction(tester, garment);
  await tester.tap(find.byIcon(Icons.tune));
  await tester.pumpAndSettle();
  await _tapSheetOption(tester, chip);
  await tester.tapAt(const Offset(5, 5));
  await tester.pumpAndSettle();
}

/// The subtitles shown under the open adjustment sheet's group titles.
List<String> _sheetNotes(WidgetTester tester) => tester
    .widgetList<PickerSheetHeader>(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(PickerSheetHeader),
      ),
    )
    .map((h) => h.description)
    .whereType<String>()
    .toList();

/// An option row's label in the open adjustment sheet.
Finder _sheetOption(String label) => find
    .descendant(of: find.byType(BottomSheet), matching: find.text(label))
    .first;

Future<void> _tapSheetOption(WidgetTester tester, String label) async {
  await tester.ensureVisible(_sheetOption(label));
  await tester.tap(_sheetOption(label));
  await tester.pump();
}

/// Selected rows show a bold label.
bool _chipSelected(WidgetTester tester, String label) =>
    tester.widget<Text>(_sheetOption(label)).style == AppTextStyle.bold16;

/// Swipes the outfit row showing [name] right until Adjust Details shows.
Future<void> _revealAdjustAction(WidgetTester tester, String name) async {
  await tester.drag(find.text(name), const Offset(300, 0));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Outfit rows whose lock action shows them locked.
int _lockedCount(WidgetTester tester) => tester
    .widgetList<SwipeActionCard>(find.byType(SwipeActionCard))
    .where((card) => card.actions.first.icon == Icons.lock_outline)
    .length;

WeatherData _weatherData() => WeatherData(
  location: 'Test City',
  temp: 30,
  high: 28,
  low: 18,
  condition: 'Clear',
  weeklyCodes: const [0],
  weeklyHighs: const [28],
  weeklyLows: const [18],
  timestamp: DateTime.now().millisecondsSinceEpoch,
);

/// Weather whose reading comes from [_read] (to hold it or fail it).
class _HeldWeather extends WeatherNotifier {
  _HeldWeather(this._read);
  final Future<WeatherData> Function() _read;

  @override
  Future<WeatherData> build() => _read();
}
