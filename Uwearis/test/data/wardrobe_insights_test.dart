import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/wardrobe_insights.dart';

/// The backend's example response (docs/requirements/wardrobe_insights.md).
Map<String, dynamic> insightsJson({
  int total = 6,
  double? rate = 0.6667,
  List<Map<String, dynamic>>? families,
  List<Map<String, dynamic>>? byCategory,
}) => {
  'rules_version': 1,
  'generated_at': '2026-12-14T15:00:00+08:00',
  'summary': {
    'eligible_garment_count': total,
    'valid_outfit_count': 3,
    'styled_garment_count': 4,
    'unstyled_garment_count': 2,
    'utilization_rate': rate,
  },
  'color_distribution': {
    'garment_count': total,
    'neutral_count': 3,
    'families':
        families ??
        [
          {
            'family': 'grey',
            'count': 3,
            'colors': [
              {'color': 'grey', 'count': 2},
              {'color': 'charcoal', 'count': 1},
            ],
          },
          {
            'family': 'multicolor',
            'count': 1,
            'colors': [
              {'color': 'multicolor', 'count': 1},
            ],
          },
          {
            'family': 'unknown',
            'count': 1,
            'colors': [
              {'color': 'unknown', 'count': 1},
            ],
          },
          {
            'family': 'blue',
            'count': 1,
            'colors': [
              {'color': 'blue', 'count': 1},
            ],
          },
        ],
    'by_category':
        byCategory ??
        [
          {
            'category': 'Top',
            'garment_count': 2,
            'neutral_count': 1,
            'families': [
              {
                'family': 'grey',
                'count': 1,
                'colors': [
                  {'color': 'grey', 'count': 1},
                ],
              },
              {
                'family': 'blue',
                'count': 1,
                'colors': [
                  {'color': 'blue', 'count': 1},
                ],
              },
            ],
          },
          {
            'category': 'Socks',
            'garment_count': 0,
            'neutral_count': 0,
            'families': <Object>[],
          },
          {
            'category': 'Unknown',
            'garment_count': 1,
            'neutral_count': 0,
            'families': <Object>[],
          },
        ],
  },
  'styling': {'limited_combination_count': 1},
  'opportunities': <Object>[],
};

void main() {
  group('WardrobeInsights.fromJson', () {
    test('reads the summary', () {
      final s = WardrobeInsights.fromJson(insightsJson()).summary;
      expect(s.totalGarments, 6);
      expect(s.outfitCombinations, 3);
      expect(s.styledGarments, 4);
      expect(s.unstyledGarments, 2);
      expect(s.utilizationRate, closeTo(0.6667, 1e-9));
    });

    test('a null utilization_rate (empty wardrobe) stays null, not 0', () {
      final s = WardrobeInsights.fromJson(
        insightsJson(total: 0, rate: null, families: []),
      ).summary;
      expect(s.utilizationRate, isNull);
    });

    test('integer-valued and float counts both parse', () {
      final json = insightsJson();
      (json['summary'] as Map)['eligible_garment_count'] = 6.0;
      (json['summary'] as Map)['utilization_rate'] = 1;
      final s = WardrobeInsights.fromJson(json).summary;
      expect(s.totalGarments, 6);
      expect(s.utilizationRate, 1.0);
    });

    test('missing sections read as empty instead of throwing', () {
      final insights = WardrobeInsights.fromJson({});
      expect(insights.summary.totalGarments, 0);
      expect(insights.summary.utilizationRate, isNull);
      expect(insights.colors.garmentCount, 0);
      expect(insights.colors.colors, isEmpty);
      expect(insights.colorsByCategory, isEmpty);
    });

    test('by_category keeps empty categories and drops ones the app does '
        'not know (never folds them into Top)', () {
      final insights = WardrobeInsights.fromJson(insightsJson());
      expect(insights.colorsByCategory.keys, [
        GarmentCategory.top,
        GarmentCategory.socks,
      ]);
      expect(insights.colorsIn(GarmentCategory.top).garmentCount, 2);
      expect(insights.colorsIn(GarmentCategory.socks).garmentCount, 0);
      expect(insights.colorsIn(GarmentCategory.socks).neutralCount, 0);
      expect(
        insights.colorsIn(GarmentCategory.shoes).garmentCount,
        0,
        reason: 'a category the backend left out reads as empty',
      );
    });

    test('category names match case-insensitively', () {
      final insights = WardrobeInsights.fromJson(
        insightsJson(
          byCategory: [
            {
              'category': 'one-piece',
              'garment_count': 1,
              'neutral_count': 1,
              'families': <Object>[],
            },
          ],
        ),
      );
      expect(insights.colorsIn(GarmentCategory.onePiece).garmentCount, 1);
    });
  });

  group('ColorDistribution.colors', () {
    test('flattens families into colours: most first, ties in GarmentColor '
        'order, unidentified last', () {
      final colors = WardrobeInsights.fromJson(insightsJson()).colors.colors;
      expect(
        [for (final c in colors) (c.color, c.count)],
        [
          (GarmentColor.grey, 2),
          (GarmentColor.charcoal, 1),
          (GarmentColor.blue, 1),
          (GarmentColor.multicolor, 1),
          (null, 1),
        ],
      );
    });

    test('the flattened counts add up to the garment count', () {
      final d = WardrobeInsights.fromJson(insightsJson()).colors;
      expect(d.colors.fold<int>(0, (s, c) => s + c.count), d.garmentCount);
    });

    test('drops colours with no garments', () {
      final d = ColorDistribution.fromJson({
        'garment_count': 1,
        'neutral_count': 1,
        'families': [
          {
            'family': 'grey',
            'count': 1,
            'colors': [
              {'color': 'grey', 'count': 1},
              {'color': 'charcoal', 'count': 0},
            ],
          },
        ],
      });
      expect([for (final c in d.colors) c.color], [GarmentColor.grey]);
    });

    test('a colour key this version does not know counts as unidentified '
        'and merges with unknown', () {
      final d = ColorDistribution.fromJson({
        'garment_count': 3,
        'neutral_count': 0,
        'families': [
          {
            'family': 'teal',
            'count': 2,
            'colors': [
              {'color': 'teal', 'count': 2},
            ],
          },
          {
            'family': 'unknown',
            'count': 1,
            'colors': [
              {'color': 'unknown', 'count': 1},
            ],
          },
        ],
      });
      expect([for (final c in d.colors) (c.color, c.count)], [(null, 3)]);
    });

    test('keeps the backend families as sent', () {
      final d = WardrobeInsights.fromJson(insightsJson()).colors;
      expect(
        [for (final f in d.families) f.family],
        ['grey', 'multicolor', 'unknown', 'blue'],
      );
    });
  });

  group('neutralRate', () {
    test('neutral / garments, multicolor and unknown in the denominator', () {
      final d = WardrobeInsights.fromJson(insightsJson()).colors;
      expect(d.neutralRate, closeTo(3 / 6, 1e-9));
    });

    test('null for no garments', () {
      expect(ColorDistribution.empty.neutralRate, isNull);
    });
  });

  group('wholePercentages', () {
    test('adds up to exactly 100', () {
      for (final counts in [
        [1, 1, 1],
        [2, 1],
        [7, 5, 3, 2, 1],
        [1, 299],
        [33, 33, 34],
      ]) {
        final p = wholePercentages(counts);
        expect(p.fold<int>(0, (s, x) => s + x), 100, reason: '$counts');
      }
    });

    test('largest remainder, ties to the earlier entry', () {
      expect(wholePercentages([1, 1, 1]), [34, 33, 33]);
      expect(wholePercentages([2, 1]), [67, 33]);
    });

    test('all zeros for a zero total', () {
      expect(wholePercentages([0, 0]), [0, 0]);
      expect(wholePercentages([]), isEmpty);
    });
  });

  group('GarmentColor', () {
    test('fromColorKey maps the backend keys, case-insensitively', () {
      expect(GarmentColorX.fromColorKey('navy'), GarmentColor.navy);
      expect(GarmentColorX.fromColorKey('Multicolor'), GarmentColor.multicolor);
      expect(GarmentColorX.fromColorKey('unknown'), isNull);
      expect(GarmentColorX.fromColorKey('teal'), isNull);
      expect(GarmentColorX.fromColorKey(null), isNull);
    });

    test('every backend canonical key has a colour', () {
      const keys = [
        'black', 'white', 'cream', 'grey', 'charcoal', 'beige', 'khaki', //
        'brown', 'navy', 'blue', 'green', 'olive', 'red', 'burgundy',
        'pink', 'purple', 'yellow', 'orange', 'multicolor',
      ];
      for (final k in keys) {
        expect(GarmentColorX.fromColorKey(k), isNotNull, reason: k);
      }
      expect(GarmentColor.values, hasLength(keys.length));
    });

    test('Multicolor round-trips through its stored label', () {
      expect(GarmentColor.multicolor.label, 'Multicolor');
      expect(GarmentColorX.tryParse('Multicolor'), GarmentColor.multicolor);
      expect(GarmentColorX.tryParse('multicolor'), GarmentColor.multicolor);
    });

    test('tryParse keeps its old answers for the 18 colours and for text '
        'naming one of them', () {
      for (final c in GarmentColor.values) {
        expect(GarmentColorX.tryParse(c.label), c);
      }
      expect(GarmentColorX.tryParse('Black & White'), GarmentColor.black);
      expect(GarmentColorX.tryParse('Charcoal Grey'), GarmentColor.charcoal);
      expect(GarmentColorX.tryParse('Teal'), isNull);
    });

    test('only Multicolor has a gradient', () {
      for (final c in GarmentColor.values) {
        expect(
          c.gradient,
          c == GarmentColor.multicolor ? isA<Gradient>() : isNull,
          reason: c.name,
        );
      }
    });
  });

  group('Garment colorKey / colorFamily', () {
    Map<String, dynamic> json([Map<String, dynamic> extra = const {}]) => {
      'id': 1,
      'name': 'Shirt',
      'category': 'Top',
      'color': 'Off-White',
      ...extra,
    };

    test('read when the backend sends them', () {
      final g = Garment.fromJson(
        json({'color_key': 'cream', 'color_family': 'white'}),
      );
      expect(g.colorKey, 'cream');
      expect(g.colorFamily, 'white');
    });

    test('a backend without them leaves both null', () {
      final g = Garment.fromJson(json());
      expect(g.colorKey, isNull);
      expect(g.colorFamily, isNull);
      expect(g.color, 'Off-White');
    });

    test('round-trip through toJson', () {
      final g = Garment.fromJson(
        json({'color_key': 'cream', 'color_family': 'white'}),
      );
      final again = Garment.fromJson(g.toJson());
      expect(again.colorKey, 'cream');
      expect(again.colorFamily, 'white');
    });

    test('a local colour change drops them (they described the old '
        'colour); other edits keep them', () {
      final g = Garment.fromJson(
        json({'color_key': 'cream', 'color_family': 'white'}),
      );
      expect(g.copyWith(name: 'Tee').colorKey, 'cream');
      final recoloured = g.copyWith(color: 'Black');
      expect(recoloured.colorKey, isNull);
      expect(recoloured.colorFamily, isNull);
      final cleared = g.copyWith(clearColor: true);
      expect(cleared.colorKey, isNull);
      expect(cleared.colorFamily, isNull);
    });

    test('passing the same colour back keeps them', () {
      final g = Garment.fromJson(
        json({'color_key': 'cream', 'color_family': 'white'}),
      );
      final same = g.copyWith(color: g.color, name: 'Tee');
      expect(same.colorKey, 'cream');
      expect(same.colorFamily, 'white');
    });
  });

  group('wrongly typed fields', () {
    test('a row whose id is not a number is dropped, not the page', () {
      final page = UnstyledGarmentPage.fromJson({
        'items': [
          {'id': '190', 'name': 'A'},
          {'id': 2, 'name': 'B', 'color_key': 3, 'category': 7},
        ],
        'total': 2,
      });
      expect([for (final g in page.items) g.id], [2]);
      expect(page.skipped, 1);
      expect(page.items.single.color, isNull);
      expect(page.items.single.category, isNull);
    });

    test('odd colour, family and count values read as unknown / 0', () {
      final insights = WardrobeInsights.fromJson(
        insightsJson(
          families: [
            {
              'family': 4,
              'count': 'x',
              'colors': [
                {'color': 3, 'count': 2},
                {'color': 'black', 'count': '1'},
              ],
            },
          ],
        ),
      );
      final family = insights.colors.families.single;
      expect(family.family, 'unknown');
      expect(family.count, 0);
      expect(
        [for (final c in family.colors) (c.color, c.count)],
        [(null, 2), (GarmentColor.black, 0)],
      );
    });

    test('odd summary values read as 0 / unavailable', () {
      final json = insightsJson();
      final summary = {
        ...json['summary'] as Map<String, dynamic>,
        'eligible_garment_count': '6',
        'utilization_rate': 'high',
      };
      final insights = WardrobeInsights.fromJson({...json, 'summary': summary});
      expect(insights.summary.totalGarments, 0);
      expect(insights.summary.utilizationRate, isNull);
    });
  });

  group('UnstyledGarmentPage', () {
    Map<String, dynamic> row(Map<String, dynamic> overrides) => {
      'id': 1,
      'name': 'Oxford Shirt',
      'category': 'Top',
      'sub_category': 'Shirt',
      'style': 'Oxford',
      'color': 'Navy Blue',
      'color_key': 'navy',
      'color_family': 'blue',
      'image_url': 'https://example.com/1.jpg?X-Goog-Signature=a',
      'image_cache_key': 'abc123',
      'created_at': '2026-12-01T10:00:00+08:00',
      ...overrides,
    };

    test('reads the documented schema; total is the backend count, not '
        'the page length', () {
      final page = UnstyledGarmentPage.fromJson({
        'items': [row({})],
        'total': 37,
        'page': 2,
        'size': 20,
      });
      final g = page.items.single;
      expect(g.id, 1);
      expect(g.name, 'Oxford Shirt');
      expect(g.category, GarmentCategory.top);
      expect(g.color, GarmentColor.navy);
      expect(g.imageUrl, startsWith('https://example.com/1.jpg'));
      expect(g.imageCacheKey, 'abc123');
      expect(page.total, 37);
      expect(page.page, 2);
      expect(page.size, 20);
    });

    test('Multicolor and Unknown colours', () {
      final page = UnstyledGarmentPage.fromJson({
        'items': [
          row({'id': 1, 'color_key': 'multicolor'}),
          row({'id': 2, 'color_key': 'unknown', 'color': null}),
          row({'id': 3, 'color_key': 'teal-ish'}),
          row({'id': 4, 'color_key': null}),
        ],
        'total': 4,
      });
      expect(
        [for (final g in page.items) g.color],
        [GarmentColor.multicolor, null, null, null],
      );
    });

    test('a category this version does not know stays unknown, not Top', () {
      final page = UnstyledGarmentPage.fromJson({
        'items': [
          row({'category': 'Unknown'}),
          row({'id': 2, 'category': 'Swimwear'}),
          row({'id': 3, 'category': 'One-piece'}),
        ],
        'total': 3,
      });
      expect(
        [for (final g in page.items) g.category],
        [null, null, GarmentCategory.onePiece],
      );
    });

    test('a row without a usable id is skipped; the rest still read', () {
      final page = UnstyledGarmentPage.fromJson({
        'items': [
          row({'id': null}),
          'not a row',
          row({
            'id': 2,
            'name': null,
            'image_url': '',
            'image_cache_key': null,
          }),
        ],
        'total': 3,
      });
      final g = page.items.single;
      expect(page.skipped, 2, reason: 'counted, so it can be reported');
      expect(page.total, 3, reason: "the backend's total stays");
      expect(g.id, 2);
      expect(g.name, '');
      expect(g.imageUrl, isNull);
      expect(g.imageCacheKey, isNull);
    });

    test('missing fields fall back without throwing', () {
      final page = UnstyledGarmentPage.fromJson(const {});
      expect(page.items, isEmpty);
      expect(page.total, 0);
    });
  });
}
