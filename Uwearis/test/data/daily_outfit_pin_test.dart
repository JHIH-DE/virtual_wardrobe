import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_temperature_band.dart';

Map<String, dynamic> _pinJson({
  Object? date = '2026-12-15',
  Object? status = 'applied',
  Object? imageUrl = 'https://example.com/357.jpg',
}) => {
  'date': date,
  'outfit_id': 357,
  'outfit_group_id': 204,
  'name': 'Check Vest Ensemble',
  'image_url': imageUrl,
  'image_cache_key': imageUrl == null ? null : 'k357',
  'garment_ids': [3, 8],
  'items': [
    {'garment_id': 3, 'role': 'top', 'order': 0},
  ],
  'temperature_bands': ['chilly', 'cool'],
  'pin_status': status,
};

Map<String, dynamic> _option(int id, {String? fit, bool pinned = false}) => {
  'outfit_id': id,
  'group_id': id,
  'result_image_url': 'https://example.com/$id.jpg',
  'temperature_fit': ?fit,
  'is_pinned': pinned,
};

void main() {
  group('DailyOutfitPin.fromJson', () {
    test('maps the pin onto its outfit version', () {
      final pin = DailyOutfitPin.fromJson(_pinJson());

      expect(pin.date, DateTime(2026, 12, 15));
      expect(pin.status, DailyPinStatus.applied);
      expect(pin.isUnavailable, isFalse);
      expect(pin.outfit.id, 357);
      expect(pin.outfit.groupId, 204);
      expect(pin.outfit.name, 'Check Vest Ensemble');
      expect(pin.outfit.garmentIds, [3, 8]);
      expect(pin.outfit.imageUrl, 'https://example.com/357.jpg');
      expect(pin.outfit.resultImageCacheKey, 'k357');
      expect(pin.outfit.temperatureBands, {
        OutfitTemperatureBand.chilly,
        OutfitTemperatureBand.cool,
      });
    });

    test('a Manual outfit without a photo has an empty image', () {
      final pin = DailyOutfitPin.fromJson(_pinJson(imageUrl: null));

      expect(pin.outfit.imageUrl, isEmpty);
      expect(pin.outfit.resultImageCacheKey, isNull);
    });

    test('unavailable; an unknown status reads as none', () {
      expect(
        DailyOutfitPin.fromJson(_pinJson(status: 'unavailable')).isUnavailable,
        isTrue,
      );
      expect(
        DailyOutfitPin.fromJson(_pinJson(status: 'later')).status,
        DailyPinStatus.none,
      );
    });

    test('throws without a valid date', () {
      expect(
        () => DailyOutfitPin.fromJson(_pinJson(date: 'soon')),
        throwsFormatException,
      );
    });
  });

  group('DailyOutfitPlan pin fields', () {
    test('keeps an outside option only when it is the pinned one', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [
          _option(1, fit: 'outside', pinned: true),
          _option(2, fit: 'comfortable'),
          _option(3, fit: 'outside'),
        ],
        'temperature_status': 'comfortable',
        'pin_status': 'applied',
        'pinned_outfit_id': 1,
      });

      expect(plan.map((o) => o.id), [1, 2]);
      expect(plan.first.isPinned, isTrue);
      expect(plan[1].isPinned, isFalse);
      expect(plan.pinStatus, DailyPinStatus.applied);
      expect(plan.pinnedOutfitId, 1);
    });

    test('an unavailable pin names the outfit not among the options', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(2)],
        'pin_status': 'unavailable',
        'pinned_outfit_id': 1,
      });

      expect(plan.pinStatus, DailyPinStatus.unavailable);
      expect(plan.pinnedOutfitId, 1);
      expect(plan.any((o) => o.isPinned), isFalse);
    });

    test('an older backend has no pin', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(2)],
      });

      expect(plan.pinStatus, DailyPinStatus.none);
      expect(plan.pinnedOutfitId, isNull);
    });

    test('refresh_reason pin_changed', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(2)],
        'refresh_required': true,
        'refresh_reason': 'pin_changed',
      });

      expect(plan.refreshReason, DailyRefreshReason.pinChanged);
    });

    test('withOutfits / withShortage keep the pin', () {
      final plan = DailyOutfitPlan.fromJson({
        'outfits': [_option(1, pinned: true)],
        'pin_status': 'applied',
        'pinned_outfit_id': 1,
      });

      for (final copy in [
        plan.withOutfits(plan.toList()),
        plan.withShortage(null),
      ]) {
        expect(copy.pinStatus, DailyPinStatus.applied);
        expect(copy.pinnedOutfitId, 1);
      }
    });
  });

  group('Outfit.pinnedDates', () {
    Outfit parse(Object? dates) => Outfit.fromJson({
      'outfit_id': 1,
      'result_image_url': '',
      'pinned_dates': dates,
    });

    test('parses and sorts the dates; drops malformed ones', () {
      expect(parse(['2026-12-20', 'x', '2026-12-13']).pinnedDates, [
        DateTime(2026, 12, 13),
        DateTime(2026, 12, 20),
      ]);
    });

    test('[] is none, null is unknown', () {
      expect(parse(<String>[]).pinnedDates, isEmpty);
      expect(parse(null).pinnedDates, isNull);
    });

    test('round-trips through toJson and survives copyWith', () {
      final outfit = parse(['2026-12-13']);

      expect(Outfit.fromJson(outfit.toJson()).pinnedDates, [
        DateTime(2026, 12, 13),
      ]);
      expect(outfit.copyWith(name: 'n').pinnedDates, [DateTime(2026, 12, 13)]);
      expect(outfit.copyWith(pinnedDates: const []).pinnedDates, isEmpty);
    });
  });

  group('Outfit.withPinChange', () {
    final day = DateTime(2026, 12, 20);
    Outfit outfit(int id, List<DateTime>? dates) =>
        Outfit(id: id, imageUrl: '', pinnedDates: dates);
    DailyOutfitPinChange pinned(int outfitId) => DailyOutfitPinChange(
      date: day,
      pin: DailyOutfitPin(
        date: day,
        status: DailyPinStatus.applied,
        outfit: outfit(outfitId, null),
      ),
    );

    test('the pinned outfit gains the day, in order', () {
      final updated = outfit(1, [
        DateTime(2026, 12, 25),
        DateTime(2026, 12, 13),
      ]).withPinChange(pinned(1));

      expect(
        updated.pinnedDates,
        [DateTime(2026, 12, 25), DateTime(2026, 12, 13), day]..sort(),
      );
    });

    test('any other outfit loses it; an unpin removes it', () {
      final holder = outfit(2, [day]);

      expect(holder.withPinChange(pinned(1)).pinnedDates, isEmpty);
      expect(
        holder.withPinChange(DailyOutfitPinChange(date: day)).pinnedDates,
        isEmpty,
      );
    });

    test('unknown dates stay unknown; nothing to change returns itself', () {
      final unknown = outfit(1, null);
      final unrelated = outfit(3, [DateTime(2026, 12, 13)]);

      expect(unknown.withPinChange(pinned(1)).pinnedDates, isNull);
      expect(identical(unrelated.withPinChange(pinned(1)), unrelated), isTrue);
    });
  });
}
