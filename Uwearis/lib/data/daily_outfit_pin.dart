import 'package:intl/intl.dart';

import 'api_enum.dart';
import 'daily_outfit_plan.dart';
import 'outfit.dart';

/// A day's pin as the backend reports it (`pin_status`).
enum DailyPinStatus {
  /// No pin for the day.
  none,

  /// The pinned outfit is the day's first option.
  applied,

  /// The pinned outfit can't be worn now (a garment deleted or not owned);
  /// the day was picked by the rules instead. The pin itself is kept.
  unavailable;

  /// Unknown or missing values read as [none].
  static DailyPinStatus fromApiValue(Object? value) =>
      enumFromSnakeApiValue(value, DailyPinStatus.values) ?? none;
}

/// `yyyy-MM-dd`, the date format of every `/daily_outfits` path and field.
String dailyOutfitDateKey(DateTime date) =>
    DateFormat('yyyy-MM-dd').format(date);

/// [value] as a local date (midnight), or null if it isn't `yyyy-MM-dd`.
DateTime? parseDailyOutfitDate(Object? value) {
  if (value is! String) return null;
  final parsed = DateTime.tryParse(value);
  return parsed == null
      ? null
      : DateTime(parsed.year, parsed.month, parsed.day);
}

/// One day the user chose an outfit for (`DailyOutfitPinOut`).
class DailyOutfitPin {
  /// Local midnight of the pinned day.
  final DateTime date;
  final DailyPinStatus status;

  /// The pinned version. Its `imageUrl` is empty for a Manual outfit
  /// without a photo (shown as a garment collage).
  final Outfit outfit;

  const DailyOutfitPin({
    required this.date,
    required this.status,
    required this.outfit,
  });

  bool get isUnavailable => status == DailyPinStatus.unavailable;

  /// Throws [FormatException] without a valid `date` or `outfit_id`.
  factory DailyOutfitPin.fromJson(Map<String, dynamic> json) {
    final date = parseDailyOutfitDate(json['date']);
    final outfitId = (json['outfit_id'] as num?)?.toInt();
    if (date == null || outfitId == null) {
      throw const FormatException('daily outfit pin without date / outfit');
    }
    return DailyOutfitPin(
      date: date,
      status: DailyPinStatus.fromApiValue(json['pin_status']),
      outfit: Outfit.fromJson({
        'outfit_id': outfitId,
        'group_id': json['outfit_group_id'],
        'name': json['name'],
        'garment_ids': json['garment_ids'],
        'result_image_url': json['image_url'],
        'result_image_cache_key': json['image_cache_key'],
        'temperature_bands': json['temperature_bands'],
      }),
    );
  }
}

/// What `PUT` / `DELETE /daily_outfits/{date}/pin` return: the day's pin
/// afterwards (null once removed) and, when that day already had a plan,
/// the plan as re-ordered by the change.
class DailyOutfitPinChange {
  /// Local midnight of the changed day.
  final DateTime date;
  final DailyOutfitPin? pin;

  /// Null when the day had no plan yet (nothing was picked for it).
  final DailyOutfitPlan? dailyOutfit;

  const DailyOutfitPinChange({required this.date, this.pin, this.dailyOutfit});
}

/// Error codes of the pin endpoints (all 400).
abstract final class DailyOutfitPinErrorCode {
  /// `params.reason`: `not_found` / `not_general` / `not_completed` /
  /// `garment_unavailable`.
  static const notPinnable = 'OUTFIT_NOT_PINNABLE';

  /// `params.today`.
  static const dateInPast = 'DAILY_OUTFIT_DATE_IN_PAST';

  /// `params.max_date`, `params.max_days`.
  static const dateTooFar = 'DAILY_OUTFIT_DATE_TOO_FAR';

  /// `params.max_days` (62): the `GET /pins` range was too long.
  static const rangeInvalid = 'DAILY_OUTFIT_PIN_RANGE_INVALID';
}

/// How far ahead a day can be pinned: the backend's default
/// `DAILY_OUTFIT_PIN_MAX_DAYS_AHEAD`. The backend has the final say
/// ([DailyOutfitPinErrorCode.dateTooFar]).
const dailyOutfitPinMaxDaysAhead = 60;

extension OutfitPinChange on Outfit {
  /// This outfit with [change] applied to its [Outfit.pinnedDates]: the
  /// changed day now belongs to the pinned outfit only. Unknown dates
  /// (null) stay unknown; returns `this` when nothing changes.
  Outfit withPinChange(DailyOutfitPinChange change) {
    final dates = pinnedDates;
    if (dates == null) return this;
    final pinnedHere = change.pin?.outfit.id == id;
    final had = dates.contains(change.date);
    if (had == pinnedHere) return this;
    return copyWith(
      pinnedDates: pinnedHere
          ? ([...dates, change.date]..sort())
          : [
              for (final d in dates)
                if (d != change.date) d,
            ],
    );
  }
}
