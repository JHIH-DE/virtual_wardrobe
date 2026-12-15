import 'dart:math' as math;

import 'garment.dart';

/// `GET /garments/insights` (backend `docs/requirements/wardrobe_insights.md`):
/// counts over the user's usable garments (not deleted, owned, not hidden)
/// and their completed `general` outfits. Read-only, free, no AI.
class WardrobeInsights {
  final WardrobeSummary summary;

  /// The whole wardrobe: Color Palette's All.
  final ColorDistribution colors;

  /// Each category the backend listed (empty ones too). A category this
  /// version doesn't know (the backend's `Unknown`) is left out; its
  /// garments still count in [colors].
  final Map<GarmentCategory, ColorDistribution> colorsByCategory;

  const WardrobeInsights({
    required this.summary,
    required this.colors,
    required this.colorsByCategory,
  });

  factory WardrobeInsights.fromJson(Map<String, dynamic> json) {
    final distribution = _map(json['color_distribution']);
    final byCategory = <GarmentCategory, ColorDistribution>{};
    final rows = distribution['by_category'];
    if (rows is List) {
      for (final row in rows.whereType<Map<String, dynamic>>()) {
        final category = _category(row['category']);
        if (category != null) {
          byCategory[category] = ColorDistribution.fromJson(row);
        }
      }
    }
    return WardrobeInsights(
      summary: WardrobeSummary.fromJson(_map(json['summary'])),
      colors: ColorDistribution.fromJson(distribution),
      colorsByCategory: byCategory,
    );
  }

  /// [colorsByCategory]'s entry, or an empty one when the backend sent none.
  ColorDistribution colorsIn(GarmentCategory category) =>
      colorsByCategory[category] ?? ColorDistribution.empty;

  static Map<String, dynamic> _map(Object? value) =>
      value is Map<String, dynamic> ? value : const {};

  static GarmentCategory? _category(Object? value) => insightCategory(value);
}

/// A count field; anything but a finite number reads as 0, so one odd value
/// can't fail the whole response.
int _count(Object? value) => value is num && value.isFinite ? value.toInt() : 0;

/// Exact match only: [GarmentCategoryX.fromApiValue] reads anything it
/// doesn't know as Top, which would add Unknown garments to Top.
GarmentCategory? insightCategory(Object? value) {
  if (value is! String) return null;
  final lower = value.toLowerCase();
  for (final c in GarmentCategory.values) {
    if (c.apiValue.toLowerCase() == lower) return c;
  }
  return null;
}

class WardrobeSummary {
  final int totalGarments;

  /// Distinct garment sets across saved outfits — not the Outfits tab's
  /// group count.
  final int outfitCombinations;
  final int styledGarments;
  final int unstyledGarments;

  /// styled / total, 0–1; null for an empty wardrobe. How much of the
  /// wardrobe has been styled, not how often it's worn.
  final double? utilizationRate;

  const WardrobeSummary({
    required this.totalGarments,
    required this.outfitCombinations,
    required this.styledGarments,
    required this.unstyledGarments,
    required this.utilizationRate,
  });

  factory WardrobeSummary.fromJson(Map<String, dynamic> json) {
    int count(String key) => _count(json[key]);
    return WardrobeSummary(
      totalGarments: count('eligible_garment_count'),
      outfitCombinations: count('valid_outfit_count'),
      styledGarments: count('styled_garment_count'),
      unstyledGarments: count('unstyled_garment_count'),
      utilizationRate: switch (json['utilization_rate']) {
        final num rate when rate.isFinite => rate.toDouble(),
        _ => null,
      },
    );
  }
}

/// The colour counts of one set of garments (the whole wardrobe or one
/// category).
class ColorDistribution {
  final int garmentCount;

  /// The backend's neutral count; multicolor and unidentified garments are
  /// in [garmentCount] but never neutral.
  final int neutralCount;

  /// The backend's families, kept as sent; the UI shows [colors].
  final List<ColorFamilyCount> families;

  const ColorDistribution({
    required this.garmentCount,
    required this.neutralCount,
    required this.families,
  });

  static const empty = ColorDistribution(
    garmentCount: 0,
    neutralCount: 0,
    families: [],
  );

  factory ColorDistribution.fromJson(Map<String, dynamic> json) {
    final families = json['families'];
    return ColorDistribution(
      garmentCount: _count(json['garment_count']),
      neutralCount: _count(json['neutral_count']),
      families: families is List
          ? families
                .whereType<Map<String, dynamic>>()
                .map(ColorFamilyCount.fromJson)
                .toList()
          : const [],
    );
  }

  /// neutral / garments, 0–1; null when there are no garments.
  double? get neutralRate =>
      garmentCount == 0 ? null : neutralCount / garmentCount;

  /// Every colour with garments, out of their families: most garments
  /// first, ties in [GarmentColor] order, unidentified last. Keys this
  /// version doesn't know count as unidentified.
  List<ColorCount> get colors {
    final counts = <GarmentColor?, int>{};
    for (final family in families) {
      for (final c in family.colors) {
        if (c.count <= 0) continue;
        counts.update(c.color, (n) => n + c.count, ifAbsent: () => c.count);
      }
    }
    int rank(GarmentColor? c) => c?.index ?? GarmentColor.values.length;
    return [for (final e in counts.entries) ColorCount(e.key, e.value)]
      ..sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        return byCount != 0 ? byCount : rank(a.color).compareTo(rank(b.color));
      });
  }
}

class ColorFamilyCount {
  final String family;
  final int count;
  final List<ColorCount> colors;

  const ColorFamilyCount({
    required this.family,
    required this.count,
    required this.colors,
  });

  factory ColorFamilyCount.fromJson(Map<String, dynamic> json) {
    final colors = json['colors'];
    return ColorFamilyCount(
      family: switch (json['family']) {
        final String family => family,
        _ => 'unknown',
      },
      count: _count(json['count']),
      colors: colors is List
          ? colors
                .whereType<Map<String, dynamic>>()
                .map(
                  (c) => ColorCount(
                    GarmentColorX.fromColorKey(switch (c['color']) {
                      final String key => key,
                      _ => null,
                    }),
                    _count(c['count']),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class ColorCount {
  /// Null: the backend couldn't identify the colour (`unknown`).
  final GarmentColor? color;
  final int count;

  const ColorCount(this.color, this.count);
}

/// Whole percentages of [counts]' total that add up to exactly 100 (largest
/// remainder; ties to the earlier entry). All zeros when the total is 0.
List<int> wholePercentages(List<int> counts) {
  final total = counts.fold<int>(0, (sum, c) => sum + c);
  if (total == 0) return List.filled(counts.length, 0);
  final exact = [for (final c in counts) c * 100 / total];
  final result = [for (final e in exact) e.floor()];
  var left = 100 - result.fold<int>(0, (sum, p) => sum + p);
  final order = List.generate(counts.length, (i) => i)
    ..sort((a, b) {
      final byRemainder = (exact[b] - result[b]).compareTo(
        exact[a] - result[a],
      );
      return byRemainder != 0 ? byRemainder : a.compareTo(b);
    });
  for (final i in order) {
    if (left == 0) break;
    result[i]++;
    left--;
  }
  return result;
}

/// One garment of `GET /garments/insights/unstyled`: only what a carousel
/// card shows. Not a [Garment] — Garment Details needs the full one, read by
/// [id] on tap.
class UnstyledGarment {
  final int id;
  final String name;

  /// Null for a category this version doesn't know.
  final GarmentCategory? category;

  /// From the backend's `color_key`; null when unidentified or unknown here.
  final GarmentColor? color;
  final String? imageUrl;
  final String? imageCacheKey;

  const UnstyledGarment({
    required this.id,
    required this.name,
    this.category,
    this.color,
    this.imageUrl,
    this.imageCacheKey,
  });

  /// Null without a usable id, so one malformed row can't fail the page.
  static UnstyledGarment? tryFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final raw = json['id'];
    final id = raw is num && raw.isFinite ? raw.toInt() : null;
    if (id == null) return null;
    String? text(String key) {
      final v = json[key];
      return v is String && v.isNotEmpty ? v : null;
    }

    return UnstyledGarment(
      id: id,
      name: text('name') ?? '',
      category: insightCategory(json['category']),
      color: GarmentColorX.fromColorKey(text('color_key')),
      imageUrl: text('image_url'),
      imageCacheKey: text('image_cache_key'),
    );
  }
}

/// One page of the Unstyled list, oldest first (`created_at`, then `id`).
class UnstyledGarmentPage {
  final List<UnstyledGarment> items;

  /// Every unstyled garment under the same filter, not just this page's.
  final int total;
  final int page;
  final int size;

  /// Rows dropped for lacking a usable id (the only required field). Paging
  /// never counts [items], so a dropped row can't end it early.
  final int skipped;

  const UnstyledGarmentPage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
    this.skipped = 0,
  });

  factory UnstyledGarmentPage.fromJson(Map<String, dynamic> json) {
    final rows = json['items'];
    final items = <UnstyledGarment>[];
    var skipped = 0;
    if (rows is List) {
      for (final row in rows) {
        final garment = UnstyledGarment.tryFromJson(row);
        if (garment == null) {
          skipped++;
        } else {
          items.add(garment);
        }
      }
    }
    return UnstyledGarmentPage(
      items: items,
      total: _count(json['total']),
      page: math.max(_count(json['page']), 1),
      size: _count(json['size']),
      skipped: skipped,
    );
  }
}
