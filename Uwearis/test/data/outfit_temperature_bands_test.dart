import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/garment_outfits_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/core/services/profile_service.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_temperature_band.dart';
import 'package:uwearis/features/widgets/common/buttons/outfit_temperature_style_filter.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

// OutfitOut.temperature_bands (backend outfit_temperature_v2.md §10.2): the
// backend's own band classification, the one Outfit Insights counts. A list
// is used as is ([] = no band); null or missing falls back to the range.

Map<String, dynamic> _json(
  int id, {
  int? minC,
  int? maxC,
  Object? bands = _missing,
  List<int> garmentIds = const [],
}) => {
  'outfit_id': id,
  'group_id': id,
  'group_type': 'general',
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'garment_ids': garmentIds,
  'suitable_temp_min_c': minC,
  'suitable_temp_max_c': maxC,
  if (!identical(bands, _missing)) 'temperature_bands': bands,
};

const _missing = Object();

Outfit _o(int id, {int? minC, int? maxC, Object? bands = _missing}) =>
    Outfit.fromJson(_json(id, minC: minC, maxC: maxC, bands: bands));

void main() {
  group('parsing', () {
    test('all seven keys, coldest first', () {
      final keys = [
        'freezing',
        'cold',
        'chilly',
        'cool',
        'mild',
        'warm',
        'hot',
      ];
      final outfit = _o(1, bands: keys);
      expect(outfit.temperatureBands, OutfitTemperatureBand.values.toSet());
      expect(outfit.toJson()['temperature_bands'], keys);
    });

    test('several bands', () {
      expect(_o(1, bands: ['cool', 'mild']).temperatureBands, {
        OutfitTemperatureBand.cool,
        OutfitTemperatureBand.mild,
      });
    });

    test('[] is no band; null and missing are unknown', () {
      expect(_o(1, bands: <String>[]).temperatureBands, isEmpty);
      expect(_o(1, bands: null).temperatureBands, isNull);
      expect(_o(1).temperatureBands, isNull);
    });

    test('unknown keys are dropped; only unknown keys is still a list (no '
        'band), never a fallback', () {
      expect(_o(1, bands: ['mild', 'scorching', 7]).temperatureBands, {
        OutfitTemperatureBand.mild,
      });
      expect(_o(1, bands: ['scorching']).temperatureBands, isEmpty);
      expect(_o(1, bands: 'mild').temperatureBands, isNull);
    });

    test('round-trips through toJson', () {
      final outfit = _o(1, bands: ['mild', 'cool']);
      expect(
        Outfit.fromJson(outfit.toJson()).temperatureBands,
        outfit.temperatureBands,
      );
      expect(Outfit.fromJson(_o(2).toJson()).temperatureBands, isNull);
    });

    test('a new range makes the bands unknown until a reply carries them', () {
      final outfit = _o(1, minC: 10, maxC: 20, bands: ['cool']);
      final edited = outfit.copyWith(
        suitableTemperature: (
          minC: 25,
          maxC: 30,
          source: OutfitTemperatureSource.manual,
        ),
      );
      expect(edited.temperatureBands, isNull);
      final settled = edited.copyWith(
        suitableTemperature: edited.suitableTemperature,
        temperatureBands: {OutfitTemperatureBand.warm},
      );
      expect(settled.temperatureBands, {OutfitTemperatureBand.warm});
      expect(outfit.copyWith(isFavorite: true).temperatureBands, {
        OutfitTemperatureBand.cool,
      });
    });
  });

  group('filter', () {
    test("the backend's bands decide, even where the range would overlap "
        '(the Insights classification)', () {
      // 18–21°C reaches into Mild, but the backend counts it Cool only.
      final outfit = _o(1, minC: 18, maxC: 21, bands: ['cool']);
      final f = OutfitTemperatureStyleFilter()..temperatures = {'mild'};
      expect(f.apply([outfit]), isEmpty);
      f.temperatures = {'cool'};
      expect(f.apply([outfit]), hasLength(1));
    });

    test('[] matches no band, without falling back to the range', () {
      final outfit = _o(1, minC: 18, maxC: 21, bands: <String>[]);
      final f = OutfitTemperatureStyleFilter();
      for (final band in OutfitTemperatureBand.values) {
        f.temperatures = {band.apiValue};
        expect(f.apply([outfit]), isEmpty, reason: band.apiValue);
      }
      expect(
        OutfitTemperatureStyleFilter().visibleTemperatureOptions([outfit]),
        isEmpty,
      );
    });

    test('null (an older backend) falls back to the range overlap', () {
      final outfit = _o(1, minC: 18, maxC: 21);
      final f = OutfitTemperatureStyleFilter()..temperatures = {'mild'};
      expect(f.apply([outfit]), hasLength(1));
    });

    test('the band chips are the bands outfits are counted in', () {
      final f = OutfitTemperatureStyleFilter();
      expect(
        f.visibleTemperatureOptions([
          _o(1, minC: 0, maxC: 40, bands: ['cold']),
          _o(2, bands: ['hot', 'warm']),
        ]),
        [
          OutfitTemperatureBand.cold,
          OutfitTemperatureBand.warm,
          OutfitTemperatureBand.hot,
        ],
      );
    });

    test('every page of outfits is filtered, not just the first', () async {
      setUpFakeAuth();
      final pages = <int, List<Map<String, dynamic>>>{
        1: [
          for (var id = 1; id <= 2; id++)
            {
              'group_id': id,
              'type': 'general',
              'outfits': [
                _json(id, bands: ['cold']),
              ],
            },
        ],
        2: [
          {
            'group_id': 3,
            'type': 'general',
            'outfits': [
              _json(3, bands: ['hot']),
            ],
          },
        ],
      };
      final requested = <int>[];
      final groups = await http.runWithClient(
        () => OutfitService().getAllOutfitGroups(size: 2),
        () => MockClient((request) async {
          final page = int.parse(request.url.queryParameters['page']!);
          requested.add(page);
          return jsonResponse(
            envelope({'items': pages[page] ?? const [], 'total': 3}),
          );
        }),
      );
      expect(requested, [1, 2]);
      final f = OutfitTemperatureStyleFilter()..temperatures = {'hot'};
      expect(f.applyToGroups(groups).map((o) => o.id), [3]);
    });
  });

  group('cache invalidation', () {
    setUp(setUpFakeAuth);

    test('a new offset re-reads My Outfits (every band moves)', () {
      var listReads = 0;
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/users/me')) {
          return jsonResponse(envelope({'temperature_offset_c': -2}));
        }
        listReads++;
        return jsonResponse(
          envelope({
            'items': [
              {
                'group_id': 1,
                'type': 'general',
                'outfits': [
                  _json(1, bands: [listReads == 1 ? 'cool' : 'mild']),
                ],
              },
            ],
            'total': 1,
          }),
        );
      });
      return http.runWithClient(() async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.listen(outfitsProvider, (_, _) {});
        await c.read(outfitsProvider.future);
        expect(listReads, 1);

        await ProfileService().updateMyProfile(temperatureOffsetC: -2);
        await pumpEventQueue();
        expect(listReads, 2);
        final outfit = c.read(outfitsProvider).value!.single.versions.single;
        expect(outfit.temperatureBands, {OutfitTemperatureBand.mild});
      }, () => client);
    });

    test("a saved range writes the reply's bands back to My Outfits", () {
      final client = MockClient(
        (request) async => jsonResponse(
          envelope({
            'items': [
              {
                'group_id': 1,
                'type': 'general',
                'outfits': [
                  _json(1, bands: ['cool']),
                ],
              },
            ],
            'total': 1,
          }),
        ),
      );
      return http.runWithClient(() async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        c.listen(outfitsProvider, (_, _) {});
        await c.read(outfitsProvider.future);
        c
            .read(outfitsProvider.notifier)
            .updateOutfitTags(
              1,
              style: const [],
              suitableTemperature: (
                minC: 25,
                maxC: 30,
                source: OutfitTemperatureSource.manual,
              ),
              temperatureBands: {OutfitTemperatureBand.warm},
            );
        final outfit = c.read(outfitsProvider).value!.single.versions.single;
        expect(outfit.temperatureBands, {OutfitTemperatureBand.warm});
      }, () => client);
    });

    group("a garment's outfit list", () {
      const garmentId = 7;

      Future<void> run(
        Future<void> Function(ProviderContainer c, int Function() reads) body,
      ) {
        var reads = 0;
        final client = MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('/by-garments')) {
            reads++;
            return jsonResponse(
              envelope([
                _json(1, bands: ['cool'], garmentIds: [garmentId, 8]),
              ]),
            );
          }
          if (path.endsWith('/users/me')) {
            return jsonResponse(envelope({'temperature_offset_c': 1}));
          }
          if (request.method == 'PATCH') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            return jsonResponse(
              envelope({
                ..._json(1, bands: ['warm']),
                ...body,
              }),
            );
          }
          return jsonResponse(envelope(null), status: 404);
        });
        return http.runWithClient(() async {
          final c = ProviderContainer();
          addTearDown(c.dispose);
          c.listen(garmentOutfitsProvider(garmentId), (_, _) {});
          await c.read(garmentOutfitsProvider(garmentId).future);
          await body(c, () => reads);
        }, () => client);
      }

      Future<void> settle(ProviderContainer c) async {
        await pumpEventQueue();
        await c.read(garmentOutfitsProvider(garmentId).future);
      }

      test('re-reads on a new offset', () {
        return run((c, reads) async {
          expect(reads(), 1);
          await ProfileService().updateMyProfile(temperatureOffsetC: 1);
          await settle(c);
          expect(reads(), 2);
        });
      });

      test("re-reads when one of its outfits gets a range; another outfit's "
          'range costs nothing', () {
        return run((c, reads) async {
          await OutfitService().updateOutfit(
            99,
            99,
            suitableTemperature: (minC: 1, maxC: 5),
          );
          await settle(c);
          expect(reads(), 1);
          await OutfitService().updateOutfit(
            1,
            1,
            suitableTemperature: (minC: 25, maxC: 30),
          );
          await settle(c);
          expect(reads(), 2);
        });
      });
    });
  });

  test('temperature-coverage keys are the same seven bands', () {
    expect(OutfitTemperatureBand.values.map((b) => b.apiValue), [
      'freezing',
      'cold',
      'chilly',
      'cool',
      'mild',
      'warm',
      'hot',
    ]);
  });
}
