import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/app/theme/app_dimens.dart';
import 'package:uwearis/core/providers/adjustment_options_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/garment_adjustment.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_edit_page.dart';
import 'package:uwearis/features/widgets/common/cards/app_list_card.dart';
import 'package:uwearis/features/widgets/common/cards/card_corner_badge.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_action_card.dart';
import 'package:uwearis/features/widgets/garment/garment_image.dart';
import 'package:uwearis/features/widgets/garment/outfit_garment_row.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

Garment _garment(int id, GarmentCategory category, String name, String sub) =>
    Garment(
      id: id,
      garmentId: id,
      name: name,
      category: category,
      subCategory: sub,
      // So Create Outfit's rows lay out the Adjust Details action too.
      adjustmentOptions: const ['sleeve'],
      uploadUrl: '',
      objectName: '',
    );

List<Garment> _closet(Locale locale) => locale.languageCode == 'zh'
    ? [
        _garment(1, GarmentCategory.top, '超大版型復古水洗牛仔卡車外套式襯衫', '襯衫'),
        _garment(2, GarmentCategory.bottom, '高腰直筒寬褲', '長褲'),
        _garment(3, GarmentCategory.shoes, '白色帆布鞋', '運動鞋'),
      ]
    : [
        _garment(
          1,
          GarmentCategory.top,
          'Oversized Vintage Windbreaker Overshirt',
          'Overshirt',
        ),
        _garment(2, GarmentCategory.bottom, 'High-Rise Wide Trousers', 'Pants'),
        _garment(3, GarmentCategory.shoes, 'Canvas Sneakers', 'Sneakers'),
      ];

/// The garment row (its GestureDetector'd card) that shows [name].
Finder _rowOf(String name) => find
    .descendant(
      of: find.ancestor(
        of: find.text(name),
        matching: find.byType(OutfitGarmentRow),
      ),
      matching: find.byType(Container),
    )
    .first;

void _expectReadableRow(WidgetTester tester, String name) {
  final row = _rowOf(name);
  final nameText = find.text(name);
  expect(
    tester.getSize(row).height,
    greaterThanOrEqualTo(84 - 0.5),
    reason: 'rows keep their default height as a minimum',
  );
  expectWithin(tester, nameText, row);
  expectNoBrokenWords(tester, nameText);
  expect(renderedLineCount(tester, nameText), lessThanOrEqualTo(2));

  // Beside the text the photo spans the row (8px inset); once a word
  // can't fit beside it, it sits above the text instead.
  final image = find.descendant(of: row, matching: find.byType(GarmentImage));
  final imageRect = tester.getRect(image);
  if (imageRect.right <= tester.getRect(nameText).left) {
    expect(imageRect.height, closeTo(tester.getSize(row).height - 16, 0.5));
  } else {
    expect(imageRect.bottom, lessThanOrEqualTo(tester.getRect(nameText).top));
  }
  expectWithin(tester, image, row);

  // Beside the photo, the text (with any side actions) is vertically
  // centered in the row.
  if (imageRect.right <= tester.getRect(nameText).left) {
    final parts = find.descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (w) => w is Text || w is CardCornerBadge,
      ),
    );
    var block = tester.getRect(parts.first);
    for (var i = 1; i < parts.evaluate().length; i++) {
      block = block.expandToInclude(tester.getRect(parts.at(i)));
    }
    final rowRect = tester.getRect(row);
    expect(
      (block.top - rowRect.top) - (rowRect.bottom - block.bottom),
      closeTo(0, 1),
      reason: 'text block $block is not centered in $rowRect',
    );
  }

  // Every action badge stays fully inside the row with its 24x44 hit box.
  final badges = find.descendant(
    of: row,
    matching: find.byType(CardCornerBadge),
  );
  for (var i = 0; i < badges.evaluate().length; i++) {
    expectWithin(tester, badges.at(i), row);
    final size = tester.getSize(badges.at(i));
    expect(size.width, greaterThanOrEqualTo(24));
    expect(size.height, greaterThanOrEqualTo(AppDimens.minTouchTarget));
  }
}

/// A closet garment that isn't in the outfit, so Add Garment stays enabled
/// (with its arrow) instead of greying out as exhausted.
final _spare = _garment(4, GarmentCategory.accessory, 'Wool Scarf', 'Scarf');

void _expectGarmentListHeaderReadable(
  WidgetTester tester,
  AppLocalizations l10n,
) {
  expect(find.text(l10n.addGarment), findsNothing);
  final list = find.byType(OutfitGarmentList);
  final title = find.text(l10n.selectedItemsTitle);
  final add = find.descendant(of: list, matching: find.text(l10n.add));
  expectWithin(tester, title, list);
  expectWithin(tester, add, list);
  expectNoBrokenWords(tester, title);
  expectNoBrokenWords(tester, add);
}

void _expectAddGarmentRowReadable(WidgetTester tester, AppLocalizations l10n) {
  final card = find.ancestor(
    of: find.text(l10n.addGarment),
    matching: find.byType(AppListCard),
  );
  expect(
    find.descendant(
      of: card,
      matching: find.byIcon(Icons.arrow_forward_ios_rounded),
    ),
    findsOneWidget,
    reason: 'Add Garment is enabled, arrow included',
  );
  final title = find.text(l10n.addGarment);
  expectWithin(tester, title, card);
  expectNoBrokenWords(tester, title);
  expectNoBrokenWords(tester, find.text(l10n.browseYourClosetHint));
}

/// Writes a 100x300 PNG — a tall photo like a pair of trousers.
Future<String> _writeTallPhoto() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 100, 300),
    Paint()..color = const Color(0xFF222222),
  );
  final image = await recorder.endRecording().toImage(100, 300);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  final dir = await Directory.systemTemp.createTemp('tall_photo');
  final file = File('${dir.path}/tall.png');
  await file.writeAsBytes(png!.buffer.asUint8List());
  return file.path;
}

/// A loaded tall photo must not stretch its row past the text's height.
Future<void> _expectTallPhotoKeepsRowHeight(
  WidgetTester tester,
  Widget Function(Garment tall) page,
) async {
  final path = (await tester.runAsync(_writeTallPhoto))!;
  final tall = Garment(
    id: 9,
    garmentId: 9,
    name: 'Cargo Pants',
    category: GarmentCategory.bottom,
    subCategory: 'Pants',
    uploadUrl: '',
    objectName: '',
    imageUrl: path,
  );
  await pumpApp(
    tester,
    page(tall),
    overrides: [
      garmentsProvider.overrideWith(
        () => SeededGarmentsNotifier([tall, _spare]),
      ),
    ],
  );
  await tester.pump();
  // File decoding runs off the fake clock.
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }

  expect(tester.getSize(_rowOf('Cargo Pants')).height, closeTo(84, 0.5));
}

void main() {
  setUpAll(loadAppFont);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setUpFakeAuth();
  });

  group('Create Outfit', () {
    for (final c in layoutCases) {
      testWidgets('garment rows stay readable, locked and unlocked, at '
          '${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c, height: 3000);
        final closet = _closet(c.locale);
        await pumpApp(
          tester,
          CreateOutfitPage(initialGarments: closet),
          overrides: [
            garmentsProvider.overrideWith(
              () => SeededGarmentsNotifier([...closet, _spare]),
            ),
            adjustmentOptionsProvider.overrideWith(
              (ref, _) async => const {
                'sleeve': AdjustmentDefinition(
                  key: 'sleeve',
                  label: 'Sleeves',
                  options: [AdjustmentOption(code: 2, label: 'Rolled')],
                ),
              },
            ),
          ],
        );
        await tester.pump();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(CreateOutfitPage)),
        );

        _expectGarmentListHeaderReadable(tester, l10n);
        final longName = closet.first.name;
        final row = _rowOf(longName);
        final card = find
            .ancestor(of: row, matching: find.byType(SwipeActionCard))
            .first;
        bool isLocked() =>
            tester.widget<SwipeActionCard>(card).actions.first.icon ==
            Icons.lock_outline;
        final initiallyLocked = isLocked();
        final toggleIcon = initiallyLocked
            ? Icons.lock_outline
            : Icons.lock_open;

        for (final g in closet) {
          _expectReadableRow(tester, g.name);
        }

        // The revealed actions sit on screen, inside the row's height.
        // Right: Adjust Details. Left: lock + remove.
        Future<void> reveal({required bool left}) async {
          await tester.drag(find.text(longName), Offset(left ? -300 : 300, 0));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        }

        final screen = Offset.zero & tester.view.physicalSize / 3;
        void expectDiscsOnScreen(List<IconData> icons) {
          for (final icon in icons) {
            final disc = find
                .ancestor(
                  of: find.byIcon(icon),
                  matching: find.byType(Material),
                )
                .first;
            expectWithin(tester, disc, card);
            final rect = tester.getRect(disc);
            expect(screen.contains(rect.topLeft), isTrue);
            expect(screen.contains(rect.bottomRight), isTrue);
          }
        }

        await reveal(left: false);
        expectDiscsOnScreen([Icons.tune]);
        await tester.tap(find.text(longName), warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await reveal(left: true);
        expectDiscsOnScreen([toggleIcon, Icons.delete_outline]);

        // Toggling lays out the other state.
        await tester.tap(find.byIcon(toggleIcon));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(isLocked(), !initiallyLocked);
        _expectReadableRow(tester, longName);

        await reveal(left: true);
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pump();
        expect(find.text(longName), findsNothing);
      });
    }
  });

  testWidgets('Create Outfit: a tall photo keeps the row at its text height', (
    tester,
  ) async {
    await _expectTallPhotoKeepsRowHeight(
      tester,
      (tall) => CreateOutfitPage(initialGarments: [tall]),
    );
  });

  testWidgets('Outfit Edit: a tall photo keeps the row at its text height', (
    tester,
  ) async {
    await _expectTallPhotoKeepsRowHeight(
      tester,
      (tall) => OutfitEditPage(
        preloadedGarments: [tall, _spare],
        initialGarments: [tall],
      ),
    );
  });

  group('Outfit Edit', () {
    for (final c in layoutCases) {
      testWidgets('garment rows stay readable at ${describeCase(c)}', (
        tester,
      ) async {
        applyLayoutCase(tester, c, height: 3000);
        final closet = _closet(c.locale);
        await pumpApp(
          tester,
          OutfitEditPage(
            preloadedGarments: [...closet, _spare],
            initialGarments: closet,
          ),
        );
        await tester.pump();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(OutfitEditPage)),
        );

        _expectAddGarmentRowReadable(tester, l10n);
        for (final g in closet) {
          _expectReadableRow(tester, g.name);
        }

        final longName = closet.first.name;
        await tester.tap(
          find.descendant(
            of: _rowOf(longName),
            matching: find.byIcon(Icons.close),
          ),
        );
        await tester.pump();
        expect(find.text(longName), findsNothing);
      });
    }
  });
}
