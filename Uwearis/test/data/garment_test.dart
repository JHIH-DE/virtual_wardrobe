import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';

void main() {
  group('GarmentCategoryX.fromApiValue', () {
    test('parses a known label, case-insensitively', () {
      expect(GarmentCategoryX.fromApiValue('Bottom'), GarmentCategory.bottom);
      expect(GarmentCategoryX.fromApiValue('bottom'), GarmentCategory.bottom);
      expect(GarmentCategoryX.fromApiValue('SHOES'), GarmentCategory.shoes);
    });

    test('falls back to top for null or an unrecognized value', () {
      expect(GarmentCategoryX.fromApiValue(null), GarmentCategory.top);
      expect(
        GarmentCategoryX.fromApiValue('not-a-category'),
        GarmentCategory.top,
      );
    });
  });

  group('GarmentFitX.fromApiValue', () {
    test('parses by enum name or label, case-insensitively', () {
      expect(GarmentFitX.fromApiValue('Skinny'), GarmentFit.skinny);
      expect(GarmentFitX.fromApiValue('slim'), GarmentFit.slim);
      expect(GarmentFitX.fromApiValue('Relaxed'), GarmentFit.relaxed);
      expect(GarmentFitX.fromApiValue('OVERSIZED'), GarmentFit.oversized);
    });

    test('returns null for null or an unrecognized value', () {
      expect(GarmentFitX.fromApiValue(null), isNull);
      expect(GarmentFitX.fromApiValue('baggy'), isNull);
    });
  });

  group('garment attribute enums', () {
    test('fromApiValue ignores case, spaces and hyphens', () {
      expect(
        GarmentSilhouetteX.fromApiValue('a line'),
        GarmentSilhouette.aLine,
      );
      expect(
        GarmentSilhouetteX.fromApiValue('Fit-And-Flare'),
        GarmentSilhouette.fitAndFlare,
      );
      expect(
        GarmentSleeveLengthX.fromApiValue('three-quarter'),
        GarmentSleeveLength.threeQuarter,
      );
      expect(
        GarmentCropLengthX.fromApiValue('Nine-length'),
        GarmentCropLength.nineLength,
      );
    });

    test('fromApiValue returns null for "", null and unknown values', () {
      expect(GarmentSilhouetteX.fromApiValue(''), isNull);
      expect(GarmentSleeveLengthX.fromApiValue(null), isNull);
      expect(GarmentCropLengthX.fromApiValue('Unknown'), isNull);
    });

    test('apiValue round-trips for every value', () {
      for (final v in GarmentSilhouette.values) {
        expect(GarmentSilhouetteX.fromApiValue(v.apiValue), v);
      }
      for (final v in GarmentSleeveLength.values) {
        expect(GarmentSleeveLengthX.fromApiValue(v.apiValue), v);
      }
      for (final v in GarmentCropLength.values) {
        expect(GarmentCropLengthX.fromApiValue(v.apiValue), v);
      }
    });

    test('silhouette options follow the category', () {
      expect(
        garmentSilhouettesByCategory[GarmentCategory.outer],
        contains(GarmentSilhouette.cocoon),
      );
      expect(
        garmentSilhouettesByCategory[GarmentCategory.top],
        isNot(contains(GarmentSilhouette.cocoon)),
      );
      expect(
        garmentSilhouettesByCategory[GarmentCategory.bottom],
        containsAll([GarmentSilhouette.tapered, GarmentSilhouette.pleated]),
      );
      expect(garmentSilhouettesByCategory[GarmentCategory.shoes], isNull);
    });
  });

  group('Garment.fromJson', () {
    test('keeps "" (not applicable) apart from null (unset)', () {
      final garment = Garment.fromJson({
        'id': 8,
        'category': 'Bottom',
        'silhouette': 'Tapered',
        'sleeve_length': '',
        'crop_length': null,
      });
      expect(garment.silhouette, 'Tapered');
      expect(garment.sleeveLength, '');
      expect(garment.cropLength, isNull);
    });

    test('parses a typical fully-populated payload', () {
      final garment = Garment.fromJson({
        'id': 7,
        'garment_id': 7,
        'name': 'Navy Blazer',
        'brand': 'Uniqlo',
        'color': 'Navy',
        'fit': 'Regular',
        'price': 89.99,
        'thickness': 2,
        'formality': 4,
        'purchase_date': '2025-03-14',
        'category': 'Outer',
        'sub_category': 'Blazer',
        'upload_url': 'https://example.com/upload',
        'object_name': 'garments/7.jpg',
        'image_url': 'https://example.com/7.jpg',
        'metadata': {'note': 'dry clean only'},
        'is_favorite': true,
        'is_deleted': true,
        'has_original_photo': true,
      });

      expect(garment.id, 7);
      expect(garment.garmentId, 7);
      expect(garment.name, 'Navy Blazer');
      expect(garment.brand, 'Uniqlo');
      expect(garment.color, 'Navy');
      expect(garment.fit, 'Regular');
      expect(garment.price, 89.99);
      expect(garment.thickness, 2);
      expect(garment.formality, 4);
      expect(garment.purchaseDate, DateTime.parse('2025-03-14'));
      expect(garment.category, GarmentCategory.outer);
      expect(garment.subCategory, 'Blazer');
      expect(garment.uploadUrl, 'https://example.com/upload');
      expect(garment.objectName, 'garments/7.jpg');
      expect(garment.imageUrl, 'https://example.com/7.jpg');
      expect(garment.metadata, {'note': 'dry clean only'});
      expect(garment.isFavorite, isTrue);
      expect(garment.isDeleted, isTrue);
      expect(garment.hasOriginalPhoto, isTrue);
    });

    test('defaults missing optional fields', () {
      final garment = Garment.fromJson({});

      expect(garment.hasOriginalPhoto, isFalse);

      expect(garment.id, isNull);
      expect(garment.garmentId, isNull);
      expect(garment.name, '');
      expect(garment.brand, isNull);
      expect(garment.color, isNull);
      expect(garment.fit, isNull);
      expect(garment.price, isNull);
      expect(garment.thickness, 0);
      expect(garment.formality, 0);
      expect(garment.purchaseDate, isNull);
      expect(garment.category, GarmentCategory.top);
      expect(garment.subCategory, '');
      expect(garment.uploadUrl, '');
      expect(garment.objectName, '');
      expect(garment.imageUrl, '');
      expect(garment.metadata, isNull);
      expect(garment.isFavorite, isFalse);
      expect(garment.isDeleted, isFalse);
    });

    test(
      'parses price/thickness/formality given as strings, same as numbers',
      () {
        final garment = Garment.fromJson({
          'price': '49.5',
          'thickness': '1',
          'formality': '4',
        });

        expect(garment.price, 49.5);
        expect(garment.thickness, 1);
        expect(garment.formality, 4);
      },
    );

    test('rounds a non-integer thickness/formality to the nearest int', () {
      final garment = Garment.fromJson({'thickness': 2.6, 'formality': '3.2'});
      expect(garment.thickness, 3);
      expect(garment.formality, 3);
    });

    test('parses id/garment_id sent as an integer-valued double', () {
      final garment = Garment.fromJson({'id': 5.0, 'garment_id': 5.0});
      expect(garment.id, 5);
      expect(garment.garmentId, 5);
    });

    test('leaves id/garment_id null when the key is absent or null', () {
      final garment = Garment.fromJson({'id': null});
      expect(garment.id, isNull);
      expect(garment.garmentId, isNull);
    });

    // Unlike price/thickness/formality, ids are never coerced from strings.
    test('throws on a non-numeric id/garment_id, contract unchanged', () {
      expect(() => Garment.fromJson({'id': 'abc'}), throwsA(isA<TypeError>()));
      expect(() => Garment.fromJson({'id': '7'}), throwsA(isA<TypeError>()));
      expect(
        () => Garment.fromJson({'garment_id': true}),
        throwsA(isA<TypeError>()),
      );
    });

    // Truncating would silently point at a different garment.
    test('throws on a fractional, NaN or Infinity id/garment_id', () {
      expect(
        () => Garment.fromJson({'id': 5.5}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Garment.fromJson({'id': double.nan}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Garment.fromJson({'garment_id': double.infinity}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Garment.fromJson({'garment_id': double.negativeInfinity}),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      'treats an unparseable purchase_date as null rather than throwing',
      () {
        final garment = Garment.fromJson({'purchase_date': 'not-a-date'});
        expect(garment.purchaseDate, isNull);
      },
    );
  });

  group('Garment.fromTripItemJson', () {
    test('takes both id and garmentId from garment_id', () {
      final garment = Garment.fromTripItemJson({
        'garment_id': 42,
        'name': 'White Sneakers',
        'color': 'White',
        'category': 'Shoes',
        'image_url': 'https://example.com/42.jpg',
      });

      expect(garment.id, 42);
      expect(garment.garmentId, 42);
      expect(garment.name, 'White Sneakers');
      expect(garment.color, 'White');
      expect(garment.category, GarmentCategory.shoes);
      expect(garment.imageUrl, 'https://example.com/42.jpg');
      // Fields the trip item response doesn't carry stay at their defaults.
      expect(garment.subCategory, '');
      expect(garment.uploadUrl, '');
      expect(garment.objectName, '');
      expect(garment.brand, isNull);
    });

    test('leaves color null when the trip item omits it', () {
      final garment = Garment.fromTripItemJson({'garment_id': 1});
      expect(garment.color, isNull);
    });

    test('parses a garment_id sent as an integer-valued double', () {
      final garment = Garment.fromTripItemJson({'garment_id': 42.0});
      expect(garment.id, 42);
      expect(garment.garmentId, 42);
    });

    test('leaves id/garmentId null when garment_id is absent', () {
      final garment = Garment.fromTripItemJson({'image_url': 'x'});
      expect(garment.id, isNull);
      expect(garment.garmentId, isNull);
    });

    test('throws on a non-numeric garment_id', () {
      expect(
        () => Garment.fromTripItemJson({'garment_id': 'abc'}),
        throwsA(isA<TypeError>()),
      );
    });

    test('throws on a fractional, NaN or Infinity garment_id', () {
      expect(
        () => Garment.fromTripItemJson({'garment_id': 5.5}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Garment.fromTripItemJson({'garment_id': double.nan}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => Garment.fromTripItemJson({'garment_id': double.infinity}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Garment.copyWith', () {
    Garment build() => Garment.fromJson({
      'id': 1,
      'garment_id': 1,
      'name': 'Base Tee',
      'category': 'Top',
      'brand': 'Uniqlo',
      'color': 'White',
      'fit': 'Regular',
      'price': 20.0,
      'purchase_date': '2025-01-01',
      'metadata': {'a': 1},
    });

    test('overrides only the given fields, keeps the rest', () {
      final updated = build().copyWith(name: 'Renamed Tee', price: 25.0);
      expect(updated.name, 'Renamed Tee');
      expect(updated.price, 25.0);
      expect(updated.brand, 'Uniqlo');
    });

    test(
      'clear flags null out their field even though the plain param is omitted',
      () {
        final original = build();
        final cleared = original.copyWith(
          clearBrand: true,
          clearColor: true,
          clearFit: true,
          clearPrice: true,
          clearPurchaseDate: true,
          clearMetadata: true,
        );

        expect(cleared.brand, isNull);
        expect(cleared.color, isNull);
        expect(cleared.fit, isNull);
        expect(cleared.price, isNull);
        expect(cleared.purchaseDate, isNull);
        expect(cleared.metadata, isNull);
        expect(cleared.name, original.name);
      },
    );

    test('clearId/clearGarmentId null out independently of each other', () {
      final cleared = build().copyWith(clearId: true);
      expect(cleared.id, isNull);
      expect(cleared.garmentId, 1);
    });

    test('isDeleted overrides, defaulting to the current value otherwise', () {
      final original = build();
      expect(original.isDeleted, isFalse);

      final restored = original.copyWith(isDeleted: true).copyWith(name: 'x');
      expect(
        restored.isDeleted,
        isTrue,
        reason: 'unrelated copyWith preserves it',
      );

      final flippedBack = restored.copyWith(isDeleted: false);
      expect(flippedBack.isDeleted, isFalse);
    });
  });

  group('ActiveGarmentsX.active', () {
    Garment garment(int id, {bool isDeleted = false}) => Garment.fromJson({
      'id': id,
      'name': 'Item $id',
      'is_deleted': isDeleted,
    });

    test('excludes soft-deleted garments, keeps the rest in order', () {
      final list = [garment(1), garment(2, isDeleted: true), garment(3)];
      expect(list.active.map((g) => g.id), [1, 3]);
    });

    test('is empty when every garment is deleted', () {
      final list = [garment(1, isDeleted: true), garment(2, isDeleted: true)];
      expect(list.active, isEmpty);
    });

    test('is unchanged when nothing is deleted', () {
      final list = [garment(1), garment(2)];
      expect(list.active, list);
    });
  });

  group('Garment.toJson', () {
    test('round-trips the fields it carries, serializing category/date', () {
      final garment = Garment.fromJson({
        'id': 7,
        'garment_id': 7,
        'name': 'Navy Blazer',
        'category': 'Outer',
        'sub_category': 'Blazer',
        'purchase_date': '2025-03-14T00:00:00.000',
        'upload_url': 'https://example.com/upload',
        'object_name': 'garments/7.jpg',
      });

      final json = garment.toJson();
      expect(json['id'], 7);
      expect(json['garment_id'], 7);
      expect(json['name'], 'Navy Blazer');
      expect(json['category'], 'Outer');
      expect(json['sub_category'], 'Blazer');
      expect(json['purchase_date'], '2025-03-14');
      expect(json['upload_url'], 'https://example.com/upload');
      expect(json['object_name'], 'garments/7.jpg');
    });

    test('serializes a null purchase_date as null, not an exception', () {
      final garment = Garment.fromJson({'name': 'No Date'});
      expect(garment.toJson()['purchase_date'], isNull);
    });

    // Backend `purchase_date` is a Pydantic `date`: a non-zero time is
    // rejected.
    test(
      'serializes purchase_date as date-only even when the DateTime has a time',
      () {
        final garment = Garment(
          name: 'Timed',
          category: GarmentCategory.top,
          subCategory: '',
          uploadUrl: '',
          objectName: '',
          purchaseDate: DateTime(2025, 3, 14, 9, 30, 45),
        );
        expect(garment.purchaseDateApiValue, '2025-03-14');
        expect(garment.toJson()['purchase_date'], '2025-03-14');
      },
    );
  });

  group('Garment.isOwned', () {
    test('defaults to owned when the API omits it', () {
      expect(Garment.fromJson({'category': 'Top'}).isOwned, isTrue);
    });

    test('round-trips is_owned', () {
      final garment = Garment.fromJson({'category': 'Top', 'is_owned': false});
      expect(garment.isOwned, isFalse);
      expect(garment.toJson()['is_owned'], isFalse);
      expect(garment.copyWith(isOwned: true).isOwned, isTrue);
    });

    test('packable drops deleted and not-yet-owned garments', () {
      final owned = Garment.fromJson({'id': 1, 'category': 'Top'});
      final notOwned = Garment.fromJson({
        'id': 2,
        'category': 'Top',
        'is_owned': false,
      });
      final deleted = Garment.fromJson({
        'id': 3,
        'category': 'Top',
        'is_deleted': true,
      });
      expect([owned, notOwned, deleted].packable.map((g) => g.id), [1]);
    });
  });

  group('is_hidden', () {
    test('round-trips and defaults to false', () {
      expect(Garment.fromJson({'category': 'Top'}).isHidden, isFalse);
      final hidden = Garment.fromJson({'category': 'Top', 'is_hidden': true});
      expect(hidden.isHidden, isTrue);
      expect(hidden.toJson()['is_hidden'], isTrue);
      expect(hidden.copyWith(isHidden: false).isHidden, isFalse);
    });

    test('pickable and packable leave hidden garments out', () {
      final visible = Garment.fromJson({'id': 1, 'category': 'Top'});
      final hidden = Garment.fromJson({
        'id': 2,
        'category': 'Top',
        'is_hidden': true,
      });
      final notOwned = Garment.fromJson({
        'id': 3,
        'category': 'Top',
        'is_owned': false,
      });
      final deleted = Garment.fromJson({
        'id': 4,
        'category': 'Top',
        'is_deleted': true,
      });
      final all = [visible, hidden, notOwned, deleted];
      expect(all.pickable.map((g) => g.id), [1, 3]);
      expect(all.packable.map((g) => g.id), [1]);
      expect(all.active.map((g) => g.id), [1, 2, 3], reason: 'unchanged');
    });
  });

  group('closure', () {
    test('parses, serializes and clears like the other attributes', () {
      final g = Garment.fromJson({
        'id': 15,
        'category': 'Outer',
        'closure': 'Button',
      });
      expect(g.closure, 'Button');
      expect(GarmentClosureX.fromApiValue(g.closure), GarmentClosure.button);
      expect(Garment.fromJson(g.toJson()).closure, 'Button');
      expect(g.copyWith(name: 'x').closure, 'Button');
      expect(g.copyWith(clearClosure: true).closure, isNull);
      expect(Garment.fromJson({'id': 1}).closure, isNull);
    });

    test('maps every API value and rejects unknown ones', () {
      for (final c in GarmentClosure.values) {
        expect(GarmentClosureX.fromApiValue(c.apiValue), c);
      }
      expect(GarmentClosureX.fromApiValue(''), isNull);
      expect(GarmentClosureX.fromApiValue('Velcro'), isNull);
    });
  });

  group('adjustment_options', () {
    test('parses string keys, ignoring anything else', () {
      final g = Garment.fromJson({
        'id': 132,
        'category': 'Outer',
        'adjustment_options': ['zipper', 3, 'sleeve'],
      });
      expect(g.adjustmentOptions, ['zipper', 'sleeve']);
    });

    test('defaults to empty when missing or not a list', () {
      expect(Garment.fromJson({'id': 1}).adjustmentOptions, isEmpty);
      expect(
        Garment.fromJson({
          'id': 1,
          'adjustment_options': 'zipper',
        }).adjustmentOptions,
        isEmpty,
      );
    });

    test('survives toJson → fromJson (GarmentService caches garments)', () {
      final g = Garment.fromJson({
        'id': 1,
        'category': 'Top',
        'adjustment_options': ['hem'],
      });
      expect(Garment.fromJson(g.toJson()).adjustmentOptions, ['hem']);
      expect(g.copyWith(name: 'x').adjustmentOptions, ['hem']);
    });
  });

  group('isLongTrousers (mirrors the backend _is_long_trousers)', () {
    bool long(Map<String, dynamic> extra) => Garment.fromJson({
      'id': 1,
      'category': 'Bottom',
      ...extra,
    }).isLongTrousers;

    test('Full- and Nine-length trousers, or no length set, count', () {
      expect(
        long({'sub_category': 'Jeans', 'crop_length': 'Full-length'}),
        isTrue,
      );
      expect(
        long({'sub_category': 'Pants', 'crop_length': 'Nine-length'}),
        isTrue,
      );
      expect(long({'sub_category': 'Jeans'}), isTrue);
      expect(long({'sub_category': 'Jeans', 'crop_length': ''}), isTrue);
      expect(
        long({'sub_category': 'Pants', 'silhouette': 'Flared'}),
        isTrue,
        reason: 'Flared is shared with trousers',
      );
    });

    test('shorter lengths, shorts and skirts do not', () {
      expect(
        long({'sub_category': 'Pants', 'crop_length': 'Seven-length'}),
        isFalse,
      );
      expect(
        long({'sub_category': 'Pants', 'crop_length': 'Five-length'}),
        isFalse,
      );
      expect(long({'sub_category': 'Denim Shorts'}), isFalse);
      expect(
        long({'sub_category': 'Maxi Skirt', 'crop_length': 'Full-length'}),
        isFalse,
      );
      expect(
        long({'sub_category': 'Bottom', 'silhouette': 'Pleated'}),
        isFalse,
      );
    });

    test('only Bottoms', () {
      expect(
        Garment.fromJson({'id': 1, 'category': 'One-piece'}).isLongTrousers,
        isFalse,
      );
    });
  });

  group('slot keys', () {
    Garment accessory(String sub, [String? style]) => Garment(
      name: 'Item',
      category: GarmentCategory.accessory,
      subCategory: sub,
      style: style,
      uploadUrl: '',
      objectName: '',
    );

    test('every headwear value shares one accessory slot', () {
      for (final g in [
        accessory('Hat'),
        accessory('Cap'),
        accessory('Bucket hat'),
        accessory('Beanie'),
        accessory('Hats & Caps'),
        accessory('Hats & Caps', 'Bucket hat'),
        accessory('Hats & Caps', 'Beanie'),
      ]) {
        expect(
          accessorySlotKey(g),
          'headwear',
          reason: '${g.subCategory}/${g.style}',
        );
      }
      expect(accessorySlotKey(accessory('Scarf')), 'scarf');
    });

    test('an accessory with an L3 style is slotted by it; without, by L2', () {
      expect(
        accessorySlotKey(accessory('Sunglasses & Glasses', 'Sunglasses')),
        isNot(accessorySlotKey(accessory('Sunglasses & Glasses', 'Glasses'))),
      );
      expect(
        accessorySlotKey(accessory('Bags', 'Tote bag')),
        isNot(accessorySlotKey(accessory('Bags', 'Backpack'))),
      );
      expect(
        accessorySlotKey(accessory('Bags', 'Tote bag')),
        accessorySlotKey(accessory('Bags', 'Tote bag')),
      );
      expect(accessorySlotKey(accessory('Bags')), 'bags');
    });

    test('base tops share one slot; other tops keep their own', () {
      for (final sub in [
        'T-shirts & Vests',
        'Polo shirts',
        'T-shirt',
        'Long sleeve T-shirt',
        'Henley',
        'Jersey',
        'Tank top',
        'Polo shirt',
      ]) {
        expect(baseTopSlotKey(sub), 'base-top', reason: sub);
      }
      for (final sub in ['Blouse', 'Hoodie', 'Button-up shirt', 'Shirts']) {
        expect(baseTopSlotKey(sub), sub.toLowerCase(), reason: sub);
      }
    });
  });

  group('style (L3)', () {
    Map<String, dynamic> json(Object? style) => {
      'id': 1,
      'name': 'Shirt',
      'category': 'Top',
      'sub_category': 'Shirts',
      'style': style,
    };

    test('parses a string; null, empty and the old tag list are no L3', () {
      expect(Garment.fromJson(json('Overshirt')).style, 'Overshirt');
      expect(Garment.fromJson(json(null)).style, isNull);
      expect(Garment.fromJson(json('')).style, isNull);
      expect(Garment.fromJson(json(['Minimal', 'Streetwear'])).style, isNull);
    });

    test('copyWith keeps, replaces or clears it', () {
      final g = Garment.fromJson(json('Overshirt'));
      expect(g.copyWith(name: 'x').style, 'Overshirt');
      expect(g.copyWith(style: 'Oxford shirt').style, 'Oxford shirt');
      expect(g.copyWith(clearStyle: true).style, isNull);
      expect(g.toJson()['style'], 'Overshirt');
    });
  });
}
