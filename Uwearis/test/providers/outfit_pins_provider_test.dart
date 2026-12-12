import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/outfit_pins_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

const _december = (year: 2026, month: 12);

Map<String, dynamic> _pin(String date, int outfitId) => {
  'date': date,
  'outfit_id': outfitId,
  'outfit_group_id': outfitId,
  'name': 'Outfit $outfitId',
  'image_url': 'https://example.com/$outfitId.jpg',
  'image_cache_key': 'k$outfitId',
  'garment_ids': [1],
  'temperature_bands': ['cool'],
  'pin_status': 'applied',
};

/// Serves `GET /pins` from [pins] and `PUT` / `DELETE /{date}/pin`, each
/// write waiting on [writeGate] when given; logs `METHOD path`.
({MockClient client, List<String> log}) _mockPins(
  List<Map<String, dynamic>> Function() pins, {
  Future<void> Function(http.Request)? writeGate,
}) {
  final log = <String>[];
  final client = MockClient((request) async {
    final path = request.url.path.split('/daily_outfits').last;
    log.add('${request.method} $path');
    if (request.method == 'GET' && path == '/pins') {
      return jsonResponse(
        envelope({
          'from': request.url.queryParameters['from'],
          'to': request.url.queryParameters['to'],
          'pins': pins(),
        }),
      );
    }
    final date = path.split('/')[1];
    await writeGate?.call(request);
    if (request.method == 'PUT') {
      final outfitId = (jsonDecode(request.body) as Map)['outfit_id'] as int;
      return jsonResponse(
        envelope({'pin': _pin(date, outfitId), 'daily_outfit': null}),
      );
    }
    return jsonResponse(envelope({'pin': null, 'daily_outfit': null}));
  });
  return (client: client, log: log);
}

void main() {
  setUp(setUpFakeAuth);

  ProviderContainer listened() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sub = container.listen(outfitPinsProvider(_december), (_, _) {});
    addTearDown(sub.close);
    return container;
  }

  test('loads the whole month, keyed by day', () {
    final mock = _mockPins(() => [_pin('2026-12-03', 1)]);
    return http.runWithClient(() async {
      final container = listened();
      final pins = await container.read(outfitPinsProvider(_december).future);

      expect(mock.log, ['GET /pins']);
      expect(pins.keys, [DateTime(2026, 12, 3)]);
      expect(pins[DateTime(2026, 12, 3)]!.outfit.id, 1);
    }, () => mock.client);
  });

  test('the request covers the first to the last day of the month', () {
    late Uri url;
    final client = MockClient((request) async {
      url = request.url;
      return jsonResponse(envelope({'pins': []}));
    });
    return http.runWithClient(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(outfitPinsProvider((year: 2027, month: 2)).future);

      expect(url.queryParameters, {'from': '2027-02-01', 'to': '2027-02-28'});
    }, () => client);
  });

  test('pin and unpin update the month in place and announce the change', () {
    final mock = _mockPins(() => [_pin('2026-12-03', 1)]);
    return http.runWithClient(() async {
      final container = listened();
      await container.read(outfitPinsProvider(_december).future);
      final notifier = container.read(outfitPinsProvider(_december).notifier);
      final announced = <DailyOutfitPinChange>[];
      final sub = OutfitPinsNotifier.pinChanges.listen(announced.add);
      addTearDown(sub.cancel);

      await notifier.pinOutfit(DateTime(2026, 12, 20), 7);
      var pins = container.read(outfitPinsProvider(_december)).value!;
      expect(pins.keys, [DateTime(2026, 12, 3), DateTime(2026, 12, 20)]);
      expect(pins[DateTime(2026, 12, 20)]!.outfit.id, 7);

      await notifier.unpinOutfit(DateTime(2026, 12, 3));
      pins = container.read(outfitPinsProvider(_december)).value!;
      expect(pins.keys, [DateTime(2026, 12, 20)]);

      await Future<void>.delayed(Duration.zero);
      expect(announced.map((c) => c.date), [
        DateTime(2026, 12, 20),
        DateTime(2026, 12, 3),
      ]);
      expect(mock.log, [
        'GET /pins',
        'PUT /2026-12-20/pin',
        'DELETE /2026-12-03/pin',
      ]);
    }, () => mock.client);
  });

  test('an earlier change to a day landing after a later one is ignored', () {
    final first = Completer<void>();
    final mock = _mockPins(
      () => [],
      writeGate: (request) async {
        if (request.body.contains('"outfit_id":1')) await first.future;
      },
    );
    return http.runWithClient(() async {
      final container = listened();
      await container.read(outfitPinsProvider(_december).future);
      final notifier = container.read(outfitPinsProvider(_december).notifier);
      final day = DateTime(2026, 12, 20);

      final earlier = notifier.pinOutfit(day, 1);
      await notifier.pinOutfit(day, 2);
      first.complete();
      await earlier;

      final pins = container.read(outfitPinsProvider(_december)).value!;
      expect(pins[day]!.outfit.id, 2);
    }, () => mock.client);
  });

  test('a reload that started before a change does not overwrite it', () {
    final reloadGate = Completer<void>();
    var reads = 0;
    final client = MockClient((request) async {
      final path = request.url.path.split('/daily_outfits').last;
      if (request.method == 'GET') {
        reads++;
        if (reads == 2) await reloadGate.future;
        return jsonResponse(envelope({'pins': []}));
      }
      final date = path.split('/')[1];
      return jsonResponse(
        envelope({'pin': _pin(date, 5), 'daily_outfit': null}),
      );
    });
    return http.runWithClient(() async {
      final container = listened();
      await container.read(outfitPinsProvider(_december).future);
      final notifier = container.read(outfitPinsProvider(_december).notifier);

      final reload = notifier.reloadPins();
      await notifier.pinOutfit(DateTime(2026, 12, 20), 5);
      reloadGate.complete();
      await reload;

      final pins = container.read(outfitPinsProvider(_december)).value!;
      expect(pins.keys, [DateTime(2026, 12, 20)]);
    }, () => client);
  });

  test('a change from before a sign-in is not applied to the next account', () {
    final gate = Completer<void>();
    final mock = _mockPins(() => [], writeGate: (_) => gate.future);
    return http.runWithClient(() async {
      final container = listened();
      await container.read(outfitPinsProvider(_december).future);
      final notifier = container.read(outfitPinsProvider(_december).notifier);

      final change = notifier.pinOutfit(DateTime(2026, 12, 20), 5);
      container.invalidate(outfitPinsProvider);
      await container.read(outfitPinsProvider(_december).future);
      gate.complete();
      await change;

      expect(container.read(outfitPinsProvider(_december)).value, isEmpty);
    }, () => mock.client);
  });

  test('a pin moves the day between outfits in My Outfits', () {
    Map<String, dynamic> group(int id, List<String> dates) => {
      'group_id': id,
      'name': null,
      'cover_outfit_id': id,
      'outfits': [
        {
          'outfit_id': id,
          'group_id': id,
          'group_type': 'general',
          'status': 'completed',
          'result_image_url': '',
          'pinned_dates': dates,
        },
      ],
    };
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/outfit')) {
        return jsonResponse(
          envelope({
            'items': [
              group(1, ['2026-12-20']),
              group(2, []),
            ],
          }),
        );
      }
      if (path.endsWith('/pins')) return jsonResponse(envelope({'pins': []}));
      return jsonResponse(
        envelope({'pin': _pin('2026-12-20', 2), 'daily_outfit': null}),
      );
    });
    return http.runWithClient(() async {
      final container = listened();
      final outfits = container.listen(outfitsProvider, (_, _) {});
      addTearDown(outfits.close);
      await container.read(outfitsProvider.future);
      await container.read(outfitPinsProvider(_december).future);

      await container
          .read(outfitPinsProvider(_december).notifier)
          .pinOutfit(DateTime(2026, 12, 20), 2);
      await Future<void>.delayed(Duration.zero);

      final byId = {
        for (final o in outfitGroupCovers(
          container.read(outfitsProvider).value!,
        ))
          o.id: o.pinnedDates,
      };
      expect(byId, {
        1: <DateTime>[],
        2: [DateTime(2026, 12, 20)],
      });
    }, () => client);
  });
}
