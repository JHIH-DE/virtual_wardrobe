import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/wardrobe_insights.dart';

/// Responses captured from the real backend (local FastAPI + MySQL, synthetic
/// users; 2026-12-14, B3.5), signed URLs redacted. Re-capture them when the
/// backend's insights schema changes; this test then shows what the App
/// still reads. The backend's own key check is
/// `tests/test_wardrobe_insights_mysql.py::test_contract_fields_the_app_reads`.
Map<String, dynamic> _data(String name) {
  final body =
      jsonDecode(
            File(
              'test/data/fixtures/wardrobe_insights/$name.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  expect(body['success'], isTrue);
  return body['data'] as Map<String, dynamic>;
}

void main() {
  // Expected values are hand-computed from the seed: 8 usable garments (a
  // hidden, an unowned and a deleted one left out); valid combinations
  // {Tee, Chinos, Loafers} (twice, one counted), {Shirt, Trousers},
  // {Shirt, Chinos}; an outfit with the hidden coat, a queued one and a trip
  // one don't count.
  test('Overview and Color Palette from a real response', () {
    final insights = WardrobeInsights.fromJson(_data('insights_a'));
    expect(insights.summary.totalGarments, 8);
    expect(insights.summary.outfitCombinations, 3);
    expect(insights.summary.styledGarments, 5);
    expect(insights.summary.unstyledGarments, 3);
    expect(insights.summary.utilizationRate, 0.625);

    expect(insights.colors.garmentCount, 8);
    expect(insights.colors.neutralCount, 4);
    expect(insights.colors.neutralRate, 0.5);
    expect(
      {for (final c in insights.colors.colors) c.color: c.count},
      {
        GarmentColor.black: 1,
        GarmentColor.white: 1,
        GarmentColor.navy: 1,
        GarmentColor.beige: 1,
        GarmentColor.burgundy: 1,
        GarmentColor.blue: 1,
        GarmentColor.multicolor: 1,
        null: 1,
      },
    );
    expect(insights.colors.colors.last.color, isNull, reason: 'unknown last');

    final shoes = insights.colorsIn(GarmentCategory.shoes);
    expect((shoes.garmentCount, shoes.neutralCount), (2, 0));
    expect(insights.colorsIn(GarmentCategory.top).garmentCount, 2);
    expect(insights.colorsIn(GarmentCategory.socks).garmentCount, 0);
    expect(insights.colorsIn(GarmentCategory.onePiece).garmentCount, 0);
  });

  test('the Unstyled page from a real response', () {
    final page = UnstyledGarmentPage.fromJson(_data('unstyled_a_all'));
    expect((page.total, page.page, page.size, page.skipped), (3, 1, 20, 0));
    expect([for (final g in page.items) g.id], [5, 6, 8]);
    final jacket = page.items.first;
    expect(jacket.name, 'Patchwork Jacket');
    expect(jacket.category, GarmentCategory.outer);
    expect(jacket.color, GarmentColor.multicolor);
    expect(jacket.imageUrl, startsWith('https://'));
    expect(jacket.imageCacheKey, hasLength(24));
    expect(page.items[1].color, isNull, reason: 'no colour → unknown');
  });

  test('a page of a long list keeps the total, not the page length', () {
    final page = UnstyledGarmentPage.fromJson(_data('unstyled_b_top_p1'));
    expect(page.items, hasLength(20));
    expect(page.total, 130);
  });

  test('an empty wardrobe', () {
    final insights = WardrobeInsights.fromJson(_data('insights_c_empty'));
    expect(insights.summary.totalGarments, 0);
    expect(insights.summary.utilizationRate, isNull);
    final page = UnstyledGarmentPage.fromJson(_data('unstyled_c_empty'));
    expect(page.items, isEmpty);
    expect(page.total, 0);
  });

  test(
    "a category the App doesn't know and an empty name stay, read safely",
    () {
      final insights = WardrobeInsights.fromJson(_data('insights_d_unknown'));
      expect(insights.summary.totalGarments, 2);
      expect(insights.colors.garmentCount, 2, reason: 'Unknown counts in All');
      final page = UnstyledGarmentPage.fromJson(_data('unstyled_d_unknown'));
      expect(page.items, hasLength(2));
      expect(page.items[1].category, isNull);
      expect(page.items[1].name, '');
      expect(page.items[0].color, GarmentColor.blue, reason: 'teal is blue');
    },
  );
}
