import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/outfit_pins_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/trip_detail_provider.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/temperature_fit.dart';
import 'package:uwearis/data/trip_outfit.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import '../helpers/seeded_notifiers.dart';

// Today's plan and the user's pins: a pin for today re-orders it at once.

final _today = DateTime(2026, 12, 12);

Map<String, dynamic> _option(
  int id, {
  String fit = 'comfortable',
  String? hint,
  bool pinned = false,
}) => {
  'outfit_id': id,
  'group_id': id,
  'status': 'completed',
  'result_image_url': 'https://example.com/$id.jpg',
  'temperature_fit': fit,
  'temperature_hint': ?hint,
  'is_pinned': pinned,
};

Map<String, dynamic> _pinJson(DateTime day, int outfitId) => {
  'date': dailyOutfitDateKey(day),
  'outfit_id': outfitId,
  'outfit_group_id': outfitId,
  'name': 'Pinned',
  'image_url': null,
  'garment_ids': [],
  'pin_status': 'applied',
};

/// [plan] answers GET (null = none yet); [onGenerate] each POST, a plan or
/// null for a 422 `wardrobe` refusal; [pinReply] the pin writes.
class _Backend {
  _Backend({this.plan, this.onGenerate});

  Map<String, dynamic>? plan;
  Map<String, dynamic>? Function()? onGenerate;
  Map<String, dynamic>? pinReply;
  var gets = 0;
  var generates = 0;

  MockClient get client => MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/daily_outfits/pins')) {
      return jsonResponse(envelope({'pins': []}));
    }
    if (path.endsWith('/pin')) return jsonResponse(envelope(pinReply));
    if (path.endsWith('/daily_outfits/generate')) {
      generates++;
      final answer = onGenerate!();
      if (answer == null) {
        return jsonResponse({
          'success': false,
          'message': 'Not enough outfits',
          'data': null,
          'error_code': 'INSUFFICIENT_OUTFIT_DATA',
          'params': {'reason': 'wardrobe'},
        }, status: 422);
      }
      return jsonResponse(envelope(plan = answer));
    }
    gets++;
    return jsonResponse(envelope(plan));
  });
}

Future<void> _withDaily(
  _Backend backend,
  Future<void> Function(ProviderContainer c) body,
) {
  return http.runWithClient(() async {
    final container = ProviderContainer(
      overrides: [
        outfitsProvider.overrideWith(
          () => SeededOutfitsNotifier([
            for (final id in [1, 2, 3])
              Outfit(id: id, groupId: id, imageUrl: 'https://example.com/$id'),
          ]),
        ),
        tripDetailProvider.overrideWithBuild(
          (_, _) => const TripOutfitCollection(),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(dailyOutfitProvider, (_, _) {});
    await container.read(dailyOutfitProvider.future);
    await body(container);
  }, () => backend.client);
}

DailyOutfitPlan _plan(ProviderContainer c) =>
    c.read(dailyOutfitProvider).value!;

Future<void> _pin(ProviderContainer c, DateTime day, int outfitId) async {
  await c
      .read(outfitPinsProvider(pinMonthOf(day)).notifier)
      .pinOutfit(day, outfitId);
  await pumpEventQueue();
}

void main() {
  setUp(setUpFakeAuth);
  setUp(() => DailyOutfitNotifier.now = () => DateTime(2026, 12, 12, 9));
  tearDown(() => DailyOutfitNotifier.now = DateTime.now);

  Map<String, dynamic> comfortable(List<int> ids) => {
    'temperature_status': 'comfortable',
    'outfits': [for (final id in ids) _option(id)],
  };

  test('applies the re-ordered plan its reply carries, reading nothing', () {
    final backend = _Backend(plan: comfortable([1, 2, 3]));
    return _withDaily(backend, (c) async {
      final gets = backend.gets;
      backend.pinReply = {
        'pin': _pinJson(_today, 9),
        'daily_outfit': {
          'temperature_status': 'comfortable',
          'outfits': [
            _option(9, fit: 'outside', hint: 'may_feel_cold', pinned: true),
            _option(1),
            _option(2),
          ],
          'pin_status': 'applied',
          'pinned_outfit_id': 9,
        },
      };

      await _pin(c, _today, 9);

      expect(_plan(c).map((o) => o.id), [9, 1, 2]);
      expect(_plan(c).first.isPinned, isTrue);
      expect(_plan(c).first.temperatureFit, TemperatureFit.outside);
      expect(_plan(c).pinStatus, DailyPinStatus.applied);
      expect(backend.gets, gets);
      expect(backend.generates, 0);
    });
  });

  test('a pin for another day leaves today alone', () {
    final backend = _Backend(plan: comfortable([1, 2, 3]));
    return _withDaily(backend, (c) async {
      final gets = backend.gets;
      final other = DateTime(2026, 12, 20);
      backend.pinReply = {'pin': _pinJson(other, 9), 'daily_outfit': null};

      await _pin(c, other, 9);

      expect(_plan(c).map((o) => o.id), [1, 2, 3]);
      expect(backend.gets, gets);
      expect(backend.generates, 0);
    });
  });

  test('a refused day generates again once today is pinned', () {
    var pinned = false;
    final backend = _Backend(
      onGenerate: () => pinned
          ? {
              'outfits': [_option(9, pinned: true)],
              'pin_status': 'applied',
              'pinned_outfit_id': 9,
            }
          : null,
    );
    return _withDaily(backend, (c) async {
      expect(_plan(c), isEmpty);
      expect(backend.generates, 1);
      pinned = true;
      backend.pinReply = {'pin': _pinJson(_today, 9), 'daily_outfit': null};

      await _pin(c, _today, 9);

      expect(backend.generates, 2);
      expect(_plan(c).single.isPinned, isTrue);
    });
  });

  test('an unpin whose reply leaves today empty generates a new plan', () {
    final backend = _Backend(
      plan: {
        'outfits': [_option(9, fit: 'outside', pinned: true)],
        'pin_status': 'applied',
        'pinned_outfit_id': 9,
      },
      onGenerate: () => comfortable([1, 2]),
    );
    return _withDaily(backend, (c) async {
      expect(_plan(c).single.id, 9);
      backend.plan = null;
      backend.pinReply = {
        'pin': null,
        'daily_outfit': {
          'outfits': [_option(9, fit: 'outside')],
        },
      };

      await c
          .read(outfitPinsProvider(pinMonthOf(_today)).notifier)
          .unpinOutfit(_today);
      await pumpEventQueue();

      expect(backend.generates, 1);
      expect(_plan(c).map((o) => o.id), [1, 2]);
    });
  });

  test('a reply that asks for a refresh re-reads instead of showing it', () {
    final backend = _Backend(plan: comfortable([1, 2, 3]));
    return _withDaily(backend, (c) async {
      final gets = backend.gets;
      backend.pinReply = {
        'pin': _pinJson(_today, 9),
        'daily_outfit': {
          ...comfortable([1]),
          'refresh_required': true,
          'refresh_reason': 'pin_changed',
        },
      };

      await _pin(c, _today, 9);

      expect(backend.gets, greaterThan(gets));
    });
  });

  test('an outfit copy from another screen keeps the Planned mark', () {
    final backend = _Backend(
      plan: {
        'outfits': [_option(1, pinned: true), _option(2)],
      },
    );
    return _withDaily(backend, (c) async {
      c
          .read(dailyOutfitProvider.notifier)
          .updateOutfit(
            Outfit(id: 1, groupId: 1, imageUrl: '', isFavorite: true),
          );

      expect(_plan(c).first.isFavorite, isTrue);
      expect(_plan(c).first.isPinned, isTrue);
    });
  });
}
