import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';

// 422 params of a daily generate: the reason is only ever the backend's.
// `required` stays the number asked for (usually 3) even with
// allow_partial, and never says anything about the reason by itself.

void main() {
  test('temperature + warmer / lighter / null', () {
    for (final (need, expected) in [
      ('warmer', DailyOutfitNeed.warmer),
      ('lighter', DailyOutfitNeed.lighter),
      (null, null),
    ]) {
      final s = DailyOutfitShortage.fromParams({
        'required': 3,
        'available': 0,
        'reason': 'temperature',
        'felt_temperature_c': 15.0,
        'need': need,
      })!;
      expect(s.reason, DailyOutfitShortageReason.temperature);
      expect(s.need, expected);
      expect(s.feltTemperatureC, 15.0);
    }
  });

  test('wardrobe never carries a need', () {
    final s = DailyOutfitShortage.fromParams({
      'required': 3,
      'available': 0,
      'reason': 'wardrobe',
      'need': 'warmer',
    })!;
    expect(s.reason, DailyOutfitShortageReason.wardrobe);
    expect(s.need, isNull);
  });

  test('required 3 with 1 or 2 available is still the reason given', () {
    for (final available in [1, 2]) {
      final s = DailyOutfitShortage.fromParams({
        'required': 3,
        'available': available,
        'reason': 'temperature',
        'need': 'lighter',
      })!;
      expect(s.reason, DailyOutfitShortageReason.temperature);
    }
  });

  test('an occasion shortage (required / available only) infers nothing', () {
    expect(
      DailyOutfitShortage.fromParams({'required': 3, 'available': 1}),
      isNull,
    );
  });

  test('an older backend (no params, unknown reason) infers nothing', () {
    expect(DailyOutfitShortage.fromParams(null), isNull);
    expect(DailyOutfitShortage.fromParams({'reason': 'weather'}), isNull);
  });
}
