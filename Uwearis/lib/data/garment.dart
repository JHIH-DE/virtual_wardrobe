import 'package:flutter/material.dart';

import 'bag_details.dart';
import 'top_details.dart';

/// Stable cache key for a garment's photo; use it everywhere it's cached so
/// replacing the image busts every copy.
String garmentImageCacheKey(int garmentId) => 'garment-job-$garmentId';

enum GarmentCategory { top, bottom, outer, onePiece, socks, shoes, accessory }

/// The order My Closet shows the categories in.
const garmentCategoryOrder = [
  GarmentCategory.top,
  GarmentCategory.bottom,
  GarmentCategory.outer,
  GarmentCategory.onePiece,
  GarmentCategory.shoes,
  GarmentCategory.socks,
  GarmentCategory.accessory,
];

extension GarmentCategoryX on GarmentCategory {
  String get label {
    switch (this) {
      case GarmentCategory.top:
        return 'Top';
      case GarmentCategory.bottom:
        return 'Bottom';
      case GarmentCategory.outer:
        return 'Outer';
      case GarmentCategory.onePiece:
        return 'One-piece';
      case GarmentCategory.socks:
        return 'Socks';
      case GarmentCategory.shoes:
        return 'Shoes';
      case GarmentCategory.accessory:
        return 'Accessory';
    }
  }

  String get apiValue => label;

  static GarmentCategory fromApiValue(String? value) {
    if (value == null) return GarmentCategory.top;
    final lower = value.toLowerCase();
    return GarmentCategory.values.firstWhere(
      (e) => e.apiValue.toLowerCase() == lower,
      orElse: () => GarmentCategory.top,
    );
  }
}

enum GarmentColor {
  black,
  white,
  // Before `grey` so a "Charcoal Grey" from the AI resolves here, not to grey.
  charcoal,
  grey,
  beige,
  cream,
  brown,
  navy,
  blue,
  green,
  olive,
  khaki,
  red,
  burgundy,
  yellow,
  orange,
  pink,
  purple,
  // Last, so tryParse still reads "Black & White" as black, as before.
  multicolor,
}

extension GarmentColorX on GarmentColor {
  /// The backend's `color_key` (`GarmentOut.color_key`, Wardrobe Insights'
  /// `color`) → its colour; null for `unknown`, a missing key, or a key this
  /// version doesn't know.
  static GarmentColor? fromColorKey(String? key) {
    if (key == null) return null;
    final lower = key.toLowerCase();
    for (final c in GarmentColor.values) {
      if (c.name == lower) return c;
    }
    return null;
  }

  /// The palette colour named in free text ("Charcoal Grey" → charcoal),
  /// or null when none is.
  static GarmentColor? tryParse(String? colorText) {
    if (colorText == null) return null;
    final normalized = colorText.trim().toLowerCase();
    for (final c in GarmentColor.values) {
      if (normalized.contains(c.name.toLowerCase()) ||
          normalized.contains(c.label.toLowerCase())) {
        return c;
      }
    }
    return null;
  }

  String get label {
    final n = name;
    return n[0].toUpperCase() + n.substring(1);
  }

  Color get color {
    switch (this) {
      case GarmentColor.black:
        return Colors.black;
      case GarmentColor.white:
        return Colors.white;
      case GarmentColor.charcoal:
        return const Color(0xFF3F3F3F);
      case GarmentColor.grey:
        return Colors.grey;
      case GarmentColor.beige:
        return const Color(0xFFF5F5DC);
      case GarmentColor.cream:
        return const Color(0xFFFFFDD0);
      case GarmentColor.brown:
        return Colors.brown;
      case GarmentColor.navy:
        return const Color(0xFF1A237E);
      case GarmentColor.blue:
        return Colors.blue;
      case GarmentColor.green:
        return Colors.green;
      case GarmentColor.olive:
        return const Color(0xFF556B2F);
      case GarmentColor.red:
        return Colors.red;
      case GarmentColor.burgundy:
        return const Color(0xFF800020);
      case GarmentColor.yellow:
        return Colors.yellow;
      case GarmentColor.orange:
        return Colors.orange;
      case GarmentColor.pink:
        return Colors.pink;
      case GarmentColor.purple:
        return Colors.purple;
      case GarmentColor.khaki:
        return const Color(0xFFC3B091);
      // Only where a single colour is unavoidable; swatches paint [gradient].
      case GarmentColor.multicolor:
        return Colors.purple;
    }
  }

  /// A swatch's fill when one colour can't show it (multicolor); null
  /// otherwise, and the swatch is [color].
  Gradient? get gradient => this == GarmentColor.multicolor
      ? SweepGradient(
          colors: [
            for (final c in _multicolorStops) c.color,
            _multicolorStops.first.color,
          ],
        )
      : null;

  static const _multicolorStops = [
    GarmentColor.red,
    GarmentColor.orange,
    GarmentColor.yellow,
    GarmentColor.green,
    GarmentColor.blue,
    GarmentColor.purple,
  ];

  Color get preferredCheckColor {
    switch (this) {
      case GarmentColor.white:
      case GarmentColor.yellow:
      case GarmentColor.beige:
      case GarmentColor.cream:
      case GarmentColor.khaki:
        return Colors.black;
      default:
        return Colors.white;
    }
  }
}

/// Ordered tight → loose; the details page's Fit picker lists it in order.
enum GarmentFit { skinny, slim, regular, relaxed, oversized }

extension GarmentFitX on GarmentFit {
  String get label {
    final n = name;
    return n[0].toUpperCase() + n.substring(1);
  }

  String get apiValue => label;

  static GarmentFit? fromApiValue(String? value) {
    if (value == null) return null;
    final lower = value.toLowerCase();
    for (final f in GarmentFit.values) {
      if (f.name.toLowerCase() == lower || f.label.toLowerCase() == lower) {
        return f;
      }
    }
    return null;
  }
}

/// Matches the backend's normalization: case, spaces, hyphens and
/// underscores don't matter ("a line" == "A-Line" == "A-line").
String _normalizeAttr(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[\s_-]'), '');

T? _attrFromApiValue<T>(String? value, List<T> values, String Function(T) api) {
  if (value == null || value.isEmpty) return null;
  final key = _normalizeAttr(value);
  for (final v in values) {
    if (_normalizeAttr(api(v)) == key) return v;
  }
  return null;
}

enum GarmentSilhouette {
  straight,
  boxy,
  longline,
  cropped,
  cocoon,
  tapered,
  balloon,
  jogger,
  flared,
  pencil,
  aLine,
  pleated,
  shift,
  fitAndFlare,
}

extension GarmentSilhouetteX on GarmentSilhouette {
  String get apiValue {
    switch (this) {
      case GarmentSilhouette.aLine:
        return 'A-line';
      case GarmentSilhouette.fitAndFlare:
        return 'Fit-and-flare';
      default:
        return name[0].toUpperCase() + name.substring(1);
    }
  }

  static GarmentSilhouette? fromApiValue(String? value) =>
      _attrFromApiValue(value, GarmentSilhouette.values, (v) => v.apiValue);
}

/// Silhouettes the backend accepts per category. Bottom covers both the
/// trouser and skirt groups (`Flared` is shared).
const Map<GarmentCategory, List<GarmentSilhouette>>
garmentSilhouettesByCategory = {
  GarmentCategory.top: [
    GarmentSilhouette.straight,
    GarmentSilhouette.boxy,
    GarmentSilhouette.longline,
    GarmentSilhouette.cropped,
  ],
  GarmentCategory.outer: [
    GarmentSilhouette.straight,
    GarmentSilhouette.boxy,
    GarmentSilhouette.longline,
    GarmentSilhouette.cocoon,
  ],
  GarmentCategory.bottom: [
    GarmentSilhouette.straight,
    GarmentSilhouette.tapered,
    GarmentSilhouette.balloon,
    GarmentSilhouette.jogger,
    GarmentSilhouette.flared,
    GarmentSilhouette.pencil,
    GarmentSilhouette.aLine,
    GarmentSilhouette.pleated,
  ],
  GarmentCategory.onePiece: [
    GarmentSilhouette.straight,
    GarmentSilhouette.shift,
    GarmentSilhouette.aLine,
    GarmentSilhouette.fitAndFlare,
  ],
};

enum GarmentSleeveLength { sleeveless, short, threeQuarter, long }

extension GarmentSleeveLengthX on GarmentSleeveLength {
  String get apiValue {
    switch (this) {
      case GarmentSleeveLength.sleeveless:
        return 'Sleeveless';
      case GarmentSleeveLength.short:
        return 'Short';
      case GarmentSleeveLength.threeQuarter:
        return 'Three-quarter';
      case GarmentSleeveLength.long:
        return 'Long';
    }
  }

  static GarmentSleeveLength? fromApiValue(String? value) =>
      _attrFromApiValue(value, GarmentSleeveLength.values, (v) => v.apiValue);
}

const Set<GarmentCategory> garmentSleeveLengthCategories = {
  GarmentCategory.top,
  GarmentCategory.outer,
  GarmentCategory.onePiece,
};

enum GarmentClosure { zipper, button, none }

extension GarmentClosureX on GarmentClosure {
  String get apiValue => switch (this) {
    GarmentClosure.zipper => 'Zipper',
    GarmentClosure.button => 'Button',
    GarmentClosure.none => 'None',
  };

  static GarmentClosure? fromApiValue(String? value) =>
      _attrFromApiValue(value, GarmentClosure.values, (v) => v.apiValue);
}

const Set<GarmentCategory> garmentClosureCategories = {GarmentCategory.outer};

enum GarmentCropLength {
  fullLength,
  nineLength,
  sevenLength,
  fiveLength,
  shorts,
}

extension GarmentCropLengthX on GarmentCropLength {
  String get apiValue {
    switch (this) {
      case GarmentCropLength.fullLength:
        return 'Full-length';
      case GarmentCropLength.nineLength:
        return 'Nine-length';
      case GarmentCropLength.sevenLength:
        return 'Seven-length';
      case GarmentCropLength.fiveLength:
        return 'Five-length';
      case GarmentCropLength.shorts:
        return 'Shorts';
    }
  }

  static GarmentCropLength? fromApiValue(String? value) =>
      _attrFromApiValue(value, GarmentCropLength.values, (v) => v.apiValue);
}

const Set<GarmentCategory> garmentCropLengthCategories = {
  GarmentCategory.bottom,
  GarmentCategory.onePiece,
};

/// Categories [GarmentFit] applies to (not shoes, socks or accessories).
const Set<GarmentCategory> garmentFitCategories = {
  GarmentCategory.top,
  GarmentCategory.bottom,
  GarmentCategory.outer,
  GarmentCategory.onePiece,
};

/// Exclusivity slot for an accessory. Keyed by its L3 [Garment.style] when
/// it has one, so types that share an L2 stay apart as they did before the
/// three-level taxonomy (sunglasses vs glasses under `Sunglasses & Glasses`,
/// a tote vs a backpack under `Bags`). All headwear still shares one slot,
/// whether stored as the L2 `Hats & Caps` or an older flat value.
String accessorySlotKey(Garment garment) {
  final sub = garment.subCategory.toLowerCase();
  const headwear = {'hats & caps', 'hat', 'cap', 'bucket hat', 'beanie'};
  if (headwear.contains(sub)) return 'headwear';
  return (garment.style ?? garment.subCategory).toLowerCase();
}

/// Base-layer slot for a top's `subCategory` (a T-shirt, polo, henley … replace
/// each other instead of stacking like a mid layer would). Mirrors the
/// backend's TEE / POLO kinds (`top_layering.top_kind()`); blouses and crop
/// tops (its OTHER_BASE) keep their own slots. Only merges values known to
/// collide. Holds both the three-level taxonomy's L2 values and the older
/// flat ones, which un-migrated data may still carry.
String baseTopSlotKey(String subCategory) {
  final normalized = subCategory.toLowerCase();
  const baseTop = {
    't-shirts & vests',
    'polo shirts',
    't-shirt',
    'long sleeve t-shirt',
    'henley',
    'jersey',
    'tank top',
    'polo shirt',
  };
  if (baseTop.contains(normalized)) return 'base-top';
  return normalized;
}

class Garment {
  final int? id;
  final int? garmentId;
  final String name;
  final String? brand;
  final String? color;

  /// The backend's reading of [color] (`GarmentOut.color_key`: one of the
  /// [GarmentColor] names, `multicolor` or `unknown`) and its family.
  /// Read-only; null from a backend without them, and after a local
  /// [copyWith] changes [color].
  final String? colorKey;
  final String? colorFamily;
  final String? fit;

  /// Raw API values. `""` means the category has no such concept (e.g. a
  /// shoe's sleeve length); `null` means applicable but not set.
  final String? silhouette;
  final String? sleeveLength;
  final String? cropLength;

  /// Outer only. `null` = not yet classified; the backend then guesses from
  /// the name, so [adjustmentOptions] stay right either way.
  final String? closure;
  final double? price;
  final DateTime? purchaseDate;
  final String? imageUrl;

  /// Backend-derived stable cache key for [imageUrl]; prefer it over the
  /// local version-counter key wherever one is available.
  final String? imageCacheKey;
  final GarmentCategory category;

  /// L2 of the three-level taxonomy (`Shirts`).
  final String subCategory;

  /// L3 under [subCategory] (`Overshirt`); null when it has none or none
  /// was picked.
  final String? style;

  /// Backend scales are 1–5; 0 means unset and is omitted from PATCH. Not
  /// shown in the UI.
  final int thickness;
  final int formality;
  final String uploadUrl;
  final String objectName;
  final Map<String, dynamic>? metadata;
  final bool isFavorite;

  /// False = "Not yet": kept for try-on/styling; the backend leaves outfits
  /// containing it out of daily suggestions.
  final bool isOwned;

  /// Hidden by the user: My Closet leaves it out unless "show hidden" is on,
  /// and the backend no longer picks it on its own. Not [isDeleted].
  final bool isHidden;

  /// Soft-deleted: the backend keeps the row because an outfit/trip item
  /// still references it. See [ActiveGarmentsX.active].
  final bool isDeleted;

  /// The backend kept the photo this garment was first analyzed from (only
  /// garments saved since 2026-11-29); its URL comes from
  /// `GarmentService.getOriginalPhoto`.
  final bool hasOriginalPhoto;

  /// Try-on adjustment keys (`zipper`, `hem`, …) the backend allows on this
  /// garment; labels and codes come from `GET /outfit/adjustment-options`.
  final List<String> adjustmentOptions;

  /// Bags only; null for every other garment and for bags analyzed before
  /// the field existed.
  final BagDetails? bagDetails;

  /// Tops only; null for every other garment and for tops not analyzed yet.
  final TopDetails? topDetails;

  const Garment({
    required this.name,
    required this.category,
    required this.subCategory,
    this.style,
    required this.uploadUrl,
    required this.objectName,
    this.thickness = 0,
    this.formality = 0,
    this.isFavorite = false,
    this.isOwned = true,
    this.isHidden = false,
    this.isDeleted = false,
    this.hasOriginalPhoto = false,
    this.adjustmentOptions = const [],
    this.bagDetails,
    this.topDetails,
    this.id,
    this.garmentId,
    this.brand,
    this.color,
    this.colorKey,
    this.colorFamily,
    this.fit,
    this.silhouette,
    this.sleeveLength,
    this.cropLength,
    this.closure,
    this.price,
    this.purchaseDate,
    this.imageUrl,
    this.imageCacheKey,
    this.metadata,
  });

  Garment copyWith({
    int? id,
    int? garmentId,
    String? name,
    String? brand,
    String? color,
    String? fit,
    String? silhouette,
    String? sleeveLength,
    String? cropLength,
    String? closure,
    double? price,
    DateTime? purchaseDate,
    GarmentCategory? category,
    String? subCategory,
    String? style,
    int? thickness,
    int? formality,
    String? uploadUrl,
    String? objectName,
    String? imageUrl,
    String? imageCacheKey,
    Map<String, dynamic>? metadata,
    bool? isFavorite,
    bool? isOwned,
    bool? isHidden,
    bool? isDeleted,
    bool? hasOriginalPhoto,
    List<String>? adjustmentOptions,
    BagDetails? bagDetails,
    TopDetails? topDetails,
    bool clearId = false,
    bool clearGarmentId = false,
    bool clearBrand = false,
    bool clearColor = false,
    bool clearFit = false,
    bool clearSilhouette = false,
    bool clearSleeveLength = false,
    bool clearCropLength = false,
    bool clearClosure = false,
    bool clearPrice = false,
    bool clearPurchaseDate = false,
    bool clearMetadata = false,
    bool clearBagDetails = false,
    bool clearTopDetails = false,
    bool clearStyle = false,
  }) {
    // The backend derives both from the colour; a local edit makes them stale.
    final colorChanged = clearColor || (color != null && color != this.color);
    return Garment(
      id: clearId ? null : (id ?? this.id),
      garmentId: clearGarmentId ? null : (garmentId ?? this.garmentId),
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      style: clearStyle ? null : (style ?? this.style),
      thickness: thickness ?? this.thickness,
      formality: formality ?? this.formality,
      name: name ?? this.name,
      brand: clearBrand ? null : (brand ?? this.brand),
      uploadUrl: uploadUrl ?? this.uploadUrl,
      objectName: objectName ?? this.objectName,
      imageUrl: imageUrl ?? this.imageUrl,
      imageCacheKey: imageCacheKey ?? this.imageCacheKey,
      color: clearColor ? null : (color ?? this.color),
      colorKey: colorChanged ? null : colorKey,
      colorFamily: colorChanged ? null : colorFamily,
      fit: clearFit ? null : (fit ?? this.fit),
      silhouette: clearSilhouette ? null : (silhouette ?? this.silhouette),
      sleeveLength: clearSleeveLength
          ? null
          : (sleeveLength ?? this.sleeveLength),
      cropLength: clearCropLength ? null : (cropLength ?? this.cropLength),
      closure: clearClosure ? null : (closure ?? this.closure),
      price: clearPrice ? null : (price ?? this.price),
      purchaseDate: clearPurchaseDate
          ? null
          : (purchaseDate ?? this.purchaseDate),
      metadata: clearMetadata ? null : (metadata ?? this.metadata),
      isFavorite: isFavorite ?? this.isFavorite,
      isOwned: isOwned ?? this.isOwned,
      isHidden: isHidden ?? this.isHidden,
      isDeleted: isDeleted ?? this.isDeleted,
      hasOriginalPhoto: hasOriginalPhoto ?? this.hasOriginalPhoto,
      adjustmentOptions: adjustmentOptions ?? this.adjustmentOptions,
      bagDetails: clearBagDetails ? null : (bagDetails ?? this.bagDetails),
      topDetails: clearTopDetails ? null : (topDetails ?? this.topDetails),
    );
  }

  /// Unlike other numeric fields, an id is never parsed from a string or
  /// rounded: a fractional id throws, since a rounded one would point at a
  /// different row.
  static int? _parseNullableId(dynamic value) {
    if (value == null) return null;
    final n = value as num;
    if (n is int) return n;
    if (n.isFinite && n == n.truncateToDouble()) return n.toInt();
    throw FormatException('API identifier must be a whole finite number: $n');
  }

  factory Garment.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic v) {
      if (v == null) return null;
      if (v is String && v.isNotEmpty) return DateTime.tryParse(v);
      return null;
    }

    double? parseNum(dynamic v) {
      if (v == null) return null;
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    int? parseIntField(dynamic v) => parseNum(v)?.round();

    return Garment(
      id: _parseNullableId(json['id']),
      garmentId: _parseNullableId(json['garment_id']),
      name: (json['name'] as String?) ?? '',
      brand: json['brand'] as String?,
      color: json['color'] as String?,
      colorKey: json['color_key'] as String?,
      colorFamily: json['color_family'] as String?,
      fit: json['fit'] as String?,
      silhouette: json['silhouette'] as String?,
      sleeveLength: json['sleeve_length'] as String?,
      cropLength: json['crop_length'] as String?,
      closure: json['closure'] as String?,
      price: parseNum(json['price']),
      thickness: parseIntField(json['thickness']) ?? 0,
      formality: parseIntField(json['formality']) ?? 0,
      purchaseDate: parseDate(json['purchase_date']),
      category: GarmentCategoryX.fromApiValue(json['category'] as String?),
      subCategory: (json['sub_category'] as String?) ?? '',
      // Older rows carried a list of style tags here; only a string is L3.
      style: switch (json['style']) {
        final String style when style.isNotEmpty => style,
        _ => null,
      },
      uploadUrl: (json['upload_url'] as String?) ?? '',
      objectName: (json['object_name'] as String?) ?? '',
      imageUrl: (json['image_url'] as String?) ?? '',
      imageCacheKey: json['image_cache_key'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>?,
      isFavorite: (json['is_favorite'] as bool?) ?? false,
      isOwned: (json['is_owned'] as bool?) ?? true,
      isHidden: (json['is_hidden'] as bool?) ?? false,
      isDeleted: (json['is_deleted'] as bool?) ?? false,
      hasOriginalPhoto: (json['has_original_photo'] as bool?) ?? false,
      adjustmentOptions: switch (json['adjustment_options']) {
        final List<dynamic> keys => keys.whereType<String>().toList(),
        _ => const [],
      },
      bagDetails: switch (json['bag_details']) {
        final Map<String, dynamic> details => BagDetails.fromJson(details),
        _ => null,
      },
      topDetails: parseTopDetails(json['top_details']),
    );
  }

  /// Display-only Garment from a trip-plan item's embedded fields. The
  /// item's own `id` is its row id, so [id] comes from `garment_id`.
  factory Garment.fromTripItemJson(Map<String, dynamic> json) {
    final garmentId = _parseNullableId(json['garment_id']);
    return Garment(
      id: garmentId,
      garmentId: garmentId,
      name: (json['name'] as String?) ?? '',
      color: json['color'] as String?,
      category: GarmentCategoryX.fromApiValue(json['category'] as String?),
      subCategory: '',
      uploadUrl: '',
      objectName: '',
      imageUrl: json['image_url'] as String?,
      imageCacheKey: json['image_cache_key'] as String?,
      isDeleted: (json['is_deleted'] as bool?) ?? false,
    );
  }

  bool get isBag => isBagGarment(category, subCategory);

  /// Ankle-length trousers, mirroring the backend's `_is_long_trousers` (what
  /// `boots_pants` needs): a Bottom that isn't a skirt or shorts, Full- or
  /// Nine-length, or with no length set.
  bool get isLongTrousers {
    if (category != GarmentCategory.bottom) return false;
    final sub = subCategory.toLowerCase();
    if (sub.contains('skirt') || sub.contains('short')) return false;
    if (_skirtOnlySilhouettes.contains(
      GarmentSilhouetteX.fromApiValue(silhouette),
    )) {
      return false;
    }
    final crop = cropLength;
    if (crop == null || crop.isEmpty) return true;
    return const {
      GarmentCropLength.fullLength,
      GarmentCropLength.nineLength,
    }.contains(GarmentCropLengthX.fromApiValue(crop));
  }

  // `Flared` is shared with trousers, so it doesn't make a skirt.
  static const _skirtOnlySilhouettes = {
    GarmentSilhouette.pencil,
    GarmentSilhouette.aLine,
    GarmentSilhouette.pleated,
  };

  /// Date-only `yyyy-MM-dd`: the backend's Pydantic `date` rejects a
  /// datetime with a non-zero time. Every request path must use this.
  String? get purchaseDateApiValue =>
      purchaseDate?.toIso8601String().split('T').first;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'garment_id': garmentId,
      'name': name,
      'brand': brand,
      'color': color,
      'color_key': colorKey,
      'color_family': colorFamily,
      'fit': fit,
      'silhouette': silhouette,
      'sleeve_length': sleeveLength,
      'crop_length': cropLength,
      'closure': closure,
      'price': price,
      'thickness': thickness,
      'formality': formality,
      'sub_category': subCategory,
      'style': style,
      'category': category.apiValue,
      'purchase_date': purchaseDateApiValue,
      'upload_url': uploadUrl,
      'object_name': objectName,
      'image_url': imageUrl,
      'metadata': metadata,
      'is_owned': isOwned,
      'is_hidden': isHidden,
      'adjustment_options': adjustmentOptions,
      'bag_details': bagDetails?.toJson(),
      'top_details': topDetails?.toJson(),
    };
  }
}

/// Tells a dismissed picker (`null` pop) apart from an explicit "None"
/// ([garment] == null).
class SelectGarmentResult {
  final Garment? garment;
  const SelectGarmentResult(this.garment);
}

/// `garmentsProvider` includes soft-deleted garments. Use `.active` wherever
/// garments are browsed or offered for selection; not for resolving an
/// existing outfit's `garment_ids`, where deleted ones must still resolve.
extension ActiveGarmentsX on List<Garment> {
  List<Garment> get active => where((g) => !g.isDeleted).toList();

  /// Garments a picker may offer: hidden ones stay out, as in My Closet.
  List<Garment> get pickable =>
      where((g) => !g.isDeleted && !g.isHidden).toList();

  /// Garments a trip may use: not-yet-owned ones can't be packed.
  List<Garment> get packable =>
      where((g) => !g.isDeleted && !g.isHidden && g.isOwned).toList();
}
