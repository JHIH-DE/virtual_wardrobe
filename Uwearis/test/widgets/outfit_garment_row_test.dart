import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_text_styles.dart';
import 'package:uwearis/core/providers/sub_category_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/garment_sub_category.dart';
import 'package:uwearis/features/widgets/common/cards/category_tag.dart';
import 'package:uwearis/features/widgets/garment/garment_image.dart';
import 'package:uwearis/features/widgets/garment/outfit_garment_row.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

Garment _garment(String name) => Garment(
  id: 1,
  name: name,
  category: GarmentCategory.top,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  imageUrl: '',
);

Future<void> _pump(WidgetTester tester, LayoutCase c, String name) async {
  applyLayoutCase(tester, c);
  await pumpApp(
    tester,
    Scaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            OutfitGarmentRow(
              garment: _garment(name),
              category: GarmentCategory.top,
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadAppFont);

  testWidgets('name is bold14, category line regular14', (tester) async {
    await _pump(tester, layoutCases.first, 'Tee');
    expect(
      tester.widget<Text>(find.text('Tee')).style?.fontSize,
      AppTextStyle.bold14.fontSize,
    );
    expect(
      tester.widget<Text>(find.text('Top')).style?.fontSize,
      AppTextStyle.regular14.fontSize,
    );
  });

  testWidgets('the photo sits beside the text at default size', (tester) async {
    await _pump(tester, layoutCases.first, 'Weatherproofed');
    final photo = tester.getRect(find.byType(GarmentImage));
    expect(
      photo.right,
      lessThanOrEqualTo(tester.getRect(find.text('Weatherproofed')).left),
    );
  });

  testWidgets('the photo moves above a word too wide to fit beside it', (
    tester,
  ) async {
    const c = (width: 320.0, scale: 2.0, locale: Locale('en'));
    await _pump(tester, c, 'Weatherproofed');
    final name = find.text('Weatherproofed');
    final photo = tester.getRect(find.byType(GarmentImage));
    expect(photo.bottom, lessThanOrEqualTo(tester.getRect(name).top));
    expectNoBrokenWords(tester, name);
  });

  testWidgets('category line: category, sub-category label', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: OutfitGarmentRow(
          garment: Garment(
            id: 2,
            name: 'Shirt',
            category: GarmentCategory.outer,
            subCategory: 'Button-up shirt',
            uploadUrl: '',
            objectName: '',
            imageUrl: '',
          ),
          category: GarmentCategory.top,
        ),
      ),
      overrides: [
        subCategoryCatalogProvider.overrideWith(
          (ref, _) async => SubCategoryCatalog(const {
            GarmentCategory.top: [
              SubCategoryOption(
                value: 'Button-up shirt',
                label: 'Shirt (label)',
              ),
            ],
          }),
        ),
      ],
    );
    await tester.pump();
    expect(find.text('Top · Shirt (label)'), findsOneWidget);
  });

  testWidgets('the name keeps one line until the text is enlarged', (
    tester,
  ) async {
    const name = 'Classic Canvas Work Jacket with Corduroy Collar';
    await _pump(tester, (
      width: 390.0,
      scale: 1.0,
      locale: const Locale('en'),
    ), name);
    expect(renderedLineCount(tester, find.text(name)), 1);
    expect(isTruncated(tester, find.text(name)), isTrue);

    await _pump(tester, (
      width: 390.0,
      scale: 1.5,
      locale: const Locale('en'),
    ), name);
    expect(renderedLineCount(tester, find.text(name)), 2);
  });

  testWidgets('details are tags under the category line', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: OutfitGarmentRow(
          garment: _garment('Jacket'),
          category: GarmentCategory.top,
          details: const ['Open', 'Rolled'],
        ),
      ),
    );
    await tester.pump();
    for (final tag in ['Open', 'Rolled']) {
      final chip = find.widgetWithText(CategoryTag, tag);
      expect(chip, findsOneWidget);
      expect(
        tester.getRect(chip).top,
        greaterThanOrEqualTo(tester.getRect(find.text('Top')).bottom),
      );
    }
  });

  for (final c in layoutCases) {
    testWidgets('adjustment tags stay whole: ${describeCase(c)}', (
      tester,
    ) async {
      const tags = ['Pants and boots: Tucked into boots', 'Pant hem: Cuffed'];
      applyLayoutCase(tester, c);
      await pumpApp(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                OutfitGarmentRow(
                  garment: _garment('Midnight Blue Pleated Cargo Pants'),
                  category: GarmentCategory.bottom,
                  details: tags,
                ),
              ],
            ),
          ),
        ),
      );
      final row = find.byType(OutfitGarmentRow);
      for (final tag in tags) {
        final text = find.text(tag);
        expect(isTruncated(tester, text), isFalse);
        expectNoBrokenWords(tester, text);
        expectWithin(tester, text, row);
      }
    });
  }
}
