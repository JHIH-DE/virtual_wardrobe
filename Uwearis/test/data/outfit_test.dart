import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment_adjustment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/temperature_fit.dart';

void main() {
  group('Outfit.fromJson', () {
    test('reads the trip outfit a daily pick came from', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 7,
        'result_image_url': '',
        'trip_plan_id': 3,
        'trip_outfit_id': 9.0,
      });
      expect(outfit.tripPlanId, 3);
      expect(outfit.tripOutfitId, 9);
      expect(outfit.copyWith(isFavorite: true).tripOutfitId, 9);
      expect(Outfit.fromJson({'outfit_id': 1}).tripPlanId, isNull);
    });

    test('parses a typical fully-populated payload', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 101,
        'group_id': 12,
        'group_type': 'general',
        'status': 'completed',
        'name': 'Relaxed City Layers',
        'garment_ids': [12, 55, 88],
        'result_image_url': 'https://example.com/outfit.jpg',
        'season': ['autumn'],
        'style': ['streetwear', 'smart_casual'],
        'error_message': null,
        'background_id': 3,
        'is_favorite': true,
      });

      expect(outfit.id, 101);
      expect(outfit.groupId, 12);
      expect(outfit.groupType, OutfitGroupType.general);
      expect(outfit.status, 'completed');
      expect(outfit.name, 'Relaxed City Layers');
      expect(outfit.garmentIds, [12, 55, 88]);
      expect(outfit.imageUrl, 'https://example.com/outfit.jpg');
      expect(outfit.seasons, ['autumn']);
      expect(outfit.style, ['streetwear', 'smart_casual']);
      expect(outfit.errorMessage, isNull);
      expect(outfit.backgroundId, 3);
      expect(outfit.isFavorite, isTrue);
    });

    test('defaults missing optional fields', () {
      final outfit = Outfit.fromJson({'outfit_id': 1});

      expect(outfit.groupId, 0);
      expect(outfit.groupType, OutfitGroupType.general);
      expect(outfit.status, 'completed');
      expect(outfit.name, isNull);
      expect(outfit.garmentIds, isEmpty);
      expect(outfit.imageUrl, '');
      expect(outfit.seasons, isEmpty);
      expect(outfit.style, isEmpty);
      expect(outfit.backgroundId, isNull);
      expect(outfit.isFavorite, isFalse);
    });

    test('parses ids given as strings, same as ints', () {
      final outfit = Outfit.fromJson({
        'outfit_id': '101',
        'group_id': '12',
        'garment_ids': ['12', '55', 88],
      });

      expect(outfit.id, 101);
      expect(outfit.groupId, 12);
      expect(outfit.garmentIds, [12, 55, 88]);
    });

    test('falls back to 0 for an unparseable id', () {
      final outfit = Outfit.fromJson({'outfit_id': 'not-a-number'});
      expect(outfit.id, 0);
    });

    test('parses ids given as a float, same as ints', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 101.0,
        'group_id': 12.0,
        'garment_ids': [12.0, 55, '88'],
      });

      expect(outfit.id, 101);
      expect(outfit.groupId, 12);
      expect(outfit.garmentIds, [12, 55, 88]);
    });

    // Some responses embed each garment as `{garment_id: ...}` / `{id: ...}`
    // instead of a bare id.
    test(
      'accepts garment_ids entries embedded as {garment_id: ...} objects',
      () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'garment_ids': [
            {'garment_id': 12, 'name': 'Denim Jacket'},
            {'garment_id': 55, 'name': 'Cargo Pants'},
          ],
        });
        expect(outfit.garmentIds, [12, 55]);
      },
    );

    test('accepts garment_ids entries embedded as {id: ...} objects', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'garment_ids': [
          {'id': 12},
          {'id': '55'},
        ],
      });
      expect(outfit.garmentIds, [12, 55]);
    });

    test('drops a garment_ids entry that has no usable id, instead of a '
        'fake 0', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'garment_ids': [
          12,
          {'name': 'no id here'},
          55,
        ],
      });
      expect(outfit.garmentIds, [12, 55]);
    });

    test('accepts season/style as a single string, not just a list', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'season': 'summer',
        'style': 'minimal',
      });

      expect(outfit.seasons, ['summer']);
      expect(outfit.style, ['minimal']);
    });

    test(
      'treats an empty season/style string as no tags, not one blank tag',
      () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'season': '',
          'style': '',
        });
        expect(outfit.seasons, isEmpty);
        expect(outfit.style, isEmpty);
      },
    );

    test('treats is_favorite of 1 the same as true (loose backend typing)', () {
      final outfit = Outfit.fromJson({'outfit_id': 1, 'is_favorite': 1});
      expect(outfit.isFavorite, isTrue);
    });

    test('reads the suitable temperature range; null ends stay open', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'suitable_temp_min_c': 15.0,
        'suitable_temp_max_c': null,
      });
      expect(outfit.suitableTempMinC, 15);
      expect(outfit.suitableTempMaxC, isNull);
    });

    group('temperature v2 fields', () {
      test('reads the optimum and a daily fit / hint', () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'suitable_temp_min_c': 12,
          'suitable_temp_max_c': 20,
          'suitable_temp_optimal_c': 15.5,
          'temperature_fit': 'near',
          'temperature_hint': 'may_feel_warm',
        });
        expect(outfit.suitableTempOptimalC, 15.5);
        expect(outfit.temperatureFit, TemperatureFit.near);
        expect(outfit.temperatureHint, TemperatureHint.mayFeelWarm);
      });

      test('an int optimum is read as a double', () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'suitable_temp_optimal_c': 16,
        });
        expect(outfit.suitableTempOptimalC, 16.0);
      });

      test('an old payload (no v2 fields) and explicit nulls read as '
          'unknown', () {
        for (final json in [
          {'outfit_id': 1},
          {
            'outfit_id': 1,
            'suitable_temp_optimal_c': null,
            'temperature_fit': null,
            'temperature_hint': null,
          },
        ]) {
          final outfit = Outfit.fromJson(json);
          expect(outfit.suitableTempOptimalC, isNull);
          expect(outfit.temperatureFit, isNull);
          expect(outfit.temperatureHint, isNull);
        }
      });

      test('an unknown or mistyped fit / hint reads as null', () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'temperature_fit': 'freezing_soon',
          'temperature_hint': 3,
        });
        expect(outfit.temperatureFit, isNull);
        expect(outfit.temperatureHint, isNull);
      });

      test('copyWith keeps them; a new range drops only the stale '
          'optimum', () {
        final outfit = Outfit.fromJson({
          'outfit_id': 1,
          'suitable_temp_min_c': 12,
          'suitable_temp_max_c': 20,
          'suitable_temp_optimal_c': 15.5,
          'temperature_fit': 'near',
          'temperature_hint': 'may_feel_cold',
        });
        final favorite = outfit.copyWith(isFavorite: true);
        expect(favorite.suitableTempOptimalC, 15.5);
        expect(favorite.temperatureHint, TemperatureHint.mayFeelCold);

        final manual = outfit.copyWith(
          suitableTemperature: (
            minC: 5,
            maxC: null,
            source: OutfitTemperatureSource.manual,
          ),
        );
        expect(manual.suitableTempOptimalC, isNull);
        expect(manual.suitableTempMaxC, isNull);
        expect(manual.temperatureFit, TemperatureFit.near);
      });

      test('toJson round-trips them', () {
        final json = Outfit.fromJson({
          'outfit_id': 1,
          'suitable_temp_optimal_c': 15.5,
          'temperature_fit': 'comfortable',
          'temperature_hint': 'may_feel_cold',
        }).toJson();
        final back = Outfit.fromJson(json);
        expect(json['temperature_fit'], 'comfortable');
        expect(json['temperature_hint'], 'may_feel_cold');
        expect(back.suitableTempOptimalC, 15.5);
        expect(back.temperatureFit, TemperatureFit.comfortable);
      });
    });
  });

  group('garment_adjustments', () {
    test('parses each garment\'s applied adjustments', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'garment_adjustments': [
          {
            'garment_id': 106,
            'adjustments': {'shirt_buttons': 2},
          },
          {
            'garment_id': 29.0,
            'adjustments': {'zipper': 1, 'sleeve': 2},
          },
        ],
      });
      expect(outfit.garmentAdjustments, {
        106: {'shirt_buttons': 2},
        29: {'zipper': 1, 'sleeve': 2},
      });
    });

    test('a missing, null or malformed field reads as none', () {
      expect(Outfit.fromJson({'outfit_id': 1}).garmentAdjustments, isEmpty);
      expect(
        Outfit.fromJson({
          'outfit_id': 1,
          'garment_adjustments': null,
        }).garmentAdjustments,
        isEmpty,
      );
      expect(
        garmentAdjustmentsFromJson([
          'x',
          {
            'garment_id': 'a',
            'adjustments': {'hem': 1},
          },
          {'garment_id': 3, 'adjustments': {}},
          {
            'garment_id': 4,
            'adjustments': {'hem': 'tucked', 'sleeve': 2},
          },
        ]),
        {
          4: {'sleeve': 2},
        },
      );
    });

    test('survives toJson / fromJson and copyWith', () {
      final outfit = Outfit(
        id: 1,
        imageUrl: '',
        garmentAdjustments: const {
          5: {'hem': 2},
        },
      );
      expect(Outfit.fromJson(outfit.toJson()).garmentAdjustments, {
        5: {'hem': 2},
      });
      expect(outfit.copyWith(name: 'x').garmentAdjustments, {
        5: {'hem': 2},
      });
    });

    test('garmentAdjustmentsEqual compares by value', () {
      expect(
        garmentAdjustmentsEqual(
          {
            1: {'a': 1, 'b': 2},
          },
          {
            1: {'b': 2, 'a': 1},
          },
        ),
        isTrue,
      );
      expect(
        garmentAdjustmentsEqual(
          {
            1: {'a': 1},
          },
          {
            1: {'a': 2},
          },
        ),
        isFalse,
      );
      expect(
        garmentAdjustmentsEqual({
          1: {'a': 1},
        }, {}),
        isFalse,
      );
    });
  });

  group('Outfit.copyWith', () {
    Outfit build() => Outfit.fromJson({
      'outfit_id': 1,
      'group_id': 12,
      'result_image_url': 'https://example.com/a.jpg',
    });

    test('overrides only the given fields, keeps the rest', () {
      final original = build();
      final updated = original.copyWith(name: 'New Name', isFavorite: true);

      expect(updated.name, 'New Name');
      expect(updated.isFavorite, isTrue);
      expect(updated.id, original.id);
      expect(updated.imageUrl, original.imageUrl);
    });

    test('keeps the suitable temperature range', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 1,
        'suitable_temp_min_c': 15,
        'suitable_temp_max_c': 21,
      }).copyWith(style: ['classic']);
      expect(outfit.suitableTempMinC, 15);
      expect(outfit.suitableTempMaxC, 21);
    });
  });

  group('Outfit.toJson', () {
    test('round-trips the fields it carries', () {
      final outfit = Outfit.fromJson({
        'outfit_id': 101,
        'group_id': 12,
        'group_type': 'general',
        'status': 'completed',
        'name': 'Relaxed City Layers',
        'garment_ids': [12, 55],
        'result_image_url': 'https://example.com/outfit.jpg',
        'season': ['autumn'],
        'style': ['streetwear'],
        'background_id': 3,
        'is_favorite': true,
      });

      final json = outfit.toJson();
      expect(json['outfit_id'], 101);
      expect(json['group_id'], 12);
      expect(json['name'], 'Relaxed City Layers');
      expect(json['garment_ids'], [12, 55]);
      expect(json['result_image_url'], 'https://example.com/outfit.jpg');
      expect(json['season'], ['autumn']);
      expect(json['style'], ['streetwear']);
      expect(json['background_id'], 3);
      expect(json['is_favorite'], true);
    });
  });

  group('groupRepresentative', () {
    Outfit v(int id, {String? name}) => Outfit(
      id: id,
      groupId: 1,
      name: name,
      imageUrl: '',
      style: const [],
      garmentIds: const [],
    );

    test('the cover when it is one of the versions', () {
      expect(groupRepresentative([v(4), v(2), v(7)], 7).id, 7);
    });

    test('the lowest id when the cover names none of the versions', () {
      expect(groupRepresentative([v(4), v(2), v(7)], 99).id, 2);
    });

    test('the lowest id when there is no cover', () {
      expect(groupRepresentative([v(4), v(2), v(7)], null).id, 2);
    });

    test('does not depend on the versions\' order', () {
      for (final order in [
        [v(2), v(4), v(7)],
        [v(7), v(4), v(2)],
        [v(4), v(7), v(2)],
      ]) {
        expect(groupRepresentative(order, null).id, 2);
        expect(groupRepresentative(order, 4).id, 4);
      }
    });

    test('a single version is its own representative', () {
      expect(groupRepresentative([v(5)], null).id, 5);
      expect(groupRepresentative([v(5)], 8).id, 5);
    });

    test('duplicate ids: the first cover match; the last lowest-id one', () {
      final firstCover = v(3, name: 'first');
      final secondCover = v(3, name: 'second');
      expect(
        groupRepresentative([v(1), firstCover, secondCover], 3),
        same(firstCover),
      );
      final firstLow = v(1, name: 'first');
      final lastLow = v(1, name: 'last');
      expect(
        groupRepresentative([firstLow, v(3), lastLow], null),
        same(lastLow),
      );
    });

    test('an empty list throws StateError, with or without a cover', () {
      expect(() => groupRepresentative(const [], null), throwsStateError);
      expect(() => groupRepresentative(const [], 3), throwsStateError);
    });
  });
}
