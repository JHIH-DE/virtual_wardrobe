import 'dart:collection';

import 'api_enum.dart';
import 'daily_outfit_pin.dart';
import 'outfit.dart';
import 'temperature_fit.dart';

/// A day's daily-outfit options in the backend's order (comfortable before
/// near), plus what the backend said about the day as a whole. It is the
/// list of options itself, so code that only needs the outfits reads it as
/// a `List<Outfit>`.
class DailyOutfitPlan extends UnmodifiableListView<Outfit> {
  /// The first option's fit (backend `temperature_status`): `near` means no
  /// option is comfortable today. Null with no options or an unknown day
  /// temperature.
  final TemperatureFit? temperatureStatus;

  /// The day's average felt temperature (offset applied); null if unknown.
  final double? feltTemperatureC;

  /// Why there are no options, when the backend said so; null otherwise
  /// (options exist, or the reason is unknown).
  final DailyOutfitShortage? shortage;

  /// The temperature the options were judged against (`temperature_*`):
  /// for today, the latest forecast. Null when unknown.
  final DailyTemperature evaluated;

  /// The temperature the options were picked at (`generated_*`, with the
  /// current offset). Null fields when unknown or on an older backend.
  final DailyTemperature generated;

  /// The backend asks for a re-pick (`refresh_required`): today's weather
  /// moved too far from [generated], or an option stopped suiting it (it's
  /// already left out). False on an older backend and on `generate`.
  final bool refreshRequired;

  /// Why [refreshRequired]; null when not, or for a reason this build
  /// doesn't know.
  final DailyRefreshReason? refreshReason;

  /// Opaque id of the conditions behind [refreshRequired]: compared for
  /// equality only, never parsed or built. Null when not required (or not
  /// sent).
  final String? refreshContext;

  /// The day's pin: [DailyPinStatus.applied] puts it first (its
  /// `Outfit.isPinned` is true), [DailyPinStatus.unavailable] means it
  /// couldn't be worn and the options were picked by the rules.
  final DailyPinStatus pinStatus;

  /// The pinned outfit's id, also when [pinStatus] is unavailable (it isn't
  /// among the options then). Null without a pin.
  final int? pinnedOutfitId;

  DailyOutfitPlan(
    super.outfits, {
    this.temperatureStatus,
    this.feltTemperatureC,
    this.shortage,
    this.evaluated = DailyTemperature.unknown,
    this.generated = DailyTemperature.unknown,
    this.refreshRequired = false,
    this.refreshReason,
    this.refreshContext,
    this.pinStatus = DailyPinStatus.none,
    this.pinnedOutfitId,
  });

  static final empty = DailyOutfitPlan(const []);

  /// The options of `GET /daily_outfits/{date}` or `generate`'s `data`.
  /// `outside` options are dropped: they are never a recommendation (the
  /// backend only returns them for a past day) — except the pinned one,
  /// which the user chose and the backend never hides.
  factory DailyOutfitPlan.fromJson(Map<String, dynamic> json) {
    final raw = json['outfits'];
    if (raw is! List) {
      throw const FormatException('daily outfit plan without outfits list');
    }
    final outfits = raw
        .whereType<Map<String, dynamic>>()
        .map(Outfit.fromJson)
        .where((o) => o.isPinned || o.temperatureFit != TemperatureFit.outside)
        .toList();
    final context = json['refresh_context'];
    return DailyOutfitPlan(
      outfits,
      temperatureStatus: outfits.isEmpty
          ? null
          : TemperatureFit.fromApiValue(json['temperature_status']),
      feltTemperatureC: _number(json['felt_temperature_c']),
      evaluated: DailyTemperature(
        meanC: _number(json['temperature_c']),
        maxC: _number(json['temperature_max_c']),
        minC: _number(json['temperature_min_c']),
        source: _string(json['temperature_source']),
        feltC: _number(json['felt_temperature_c']),
      ),
      generated: DailyTemperature(
        maxC: _number(json['generated_temperature_max_c']),
        minC: _number(json['generated_temperature_min_c']),
        source: _string(json['generated_temperature_source']),
        feltC: _number(json['generated_felt_temperature_c']),
      ),
      refreshRequired: json['refresh_required'] == true,
      refreshReason: enumFromSnakeApiValue(
        json['refresh_reason'],
        DailyRefreshReason.values,
      ),
      refreshContext: context is String && context.isNotEmpty ? context : null,
      pinStatus: DailyPinStatus.fromApiValue(json['pin_status']),
      pinnedOutfitId: (json['pinned_outfit_id'] as num?)?.toInt(),
    );
  }

  static double? _number(Object? v) => v is num ? v.toDouble() : null;
  static String? _string(Object? v) => v is String ? v : null;

  /// Every option is only near today's temperature.
  bool get isOnlyNear => isNotEmpty && temperatureStatus == TemperatureFit.near;

  /// The same day with [outfits] in place of its options.
  DailyOutfitPlan withOutfits(List<Outfit> outfits) => DailyOutfitPlan(
    outfits,
    temperatureStatus: outfits.isEmpty ? null : temperatureStatus,
    feltTemperatureC: feltTemperatureC,
    evaluated: evaluated,
    generated: generated,
    refreshRequired: refreshRequired,
    refreshReason: refreshReason,
    refreshContext: refreshContext,
    pinStatus: pinStatus,
    pinnedOutfitId: pinnedOutfitId,
  );

  /// The same day with [shortage] as the reason it has no options.
  DailyOutfitPlan withShortage(DailyOutfitShortage? shortage) =>
      DailyOutfitPlan(
        this,
        temperatureStatus: temperatureStatus,
        feltTemperatureC: feltTemperatureC,
        shortage: shortage,
        evaluated: evaluated,
        generated: generated,
        refreshRequired: refreshRequired,
        refreshReason: refreshReason,
        refreshContext: refreshContext,
        pinStatus: pinStatus,
        pinnedOutfitId: pinnedOutfitId,
      );
}

/// One of a day's temperatures as the backend reports it; any part may be
/// unknown. [feltC] has the user's current offset applied.
class DailyTemperature {
  final double? meanC;
  final double? maxC;
  final double? minC;

  /// `forecast`, `historical`, `manual`, ... — kept as sent.
  final String? source;
  final double? feltC;

  const DailyTemperature({
    this.meanC,
    this.maxC,
    this.minC,
    this.source,
    this.feltC,
  });

  static const unknown = DailyTemperature();
}

/// `refresh_reason` of a daily plan that needs a re-pick.
enum DailyRefreshReason {
  /// Today's felt temperature is 3°C or more away from the one the options
  /// were picked at.
  temperatureChanged,

  /// An option no longer suits today (it's been left out of the plan).
  outfitOutside,

  /// The day's pin became usable again, or the pinned first option no
  /// longer is.
  pinChanged,
}

/// `params.reason` of a 422 `INSUFFICIENT_OUTFIT_DATA`.
enum DailyOutfitShortageReason {
  /// Enough outfits, none suited to the day's temperature.
  temperature,

  /// Too few complete outfits regardless of temperature.
  wardrobe,
}

/// `params.need` (only with [DailyOutfitShortageReason.temperature]).
enum DailyOutfitNeed { warmer, lighter }

/// Why `generate` found no outfit for a day, from the 422's `params`.
class DailyOutfitShortage {
  final DailyOutfitShortageReason reason;

  /// Null when outfits are missing on both sides, or for [reason] wardrobe.
  final DailyOutfitNeed? need;
  final double? feltTemperatureC;

  const DailyOutfitShortage({
    required this.reason,
    this.need,
    this.feltTemperatureC,
  });

  /// Null for params without a known `reason` (an older backend): the
  /// caller then keeps its previous handling.
  static DailyOutfitShortage? fromParams(Map<String, dynamic>? params) {
    if (params == null) return null;
    final reason = enumFromSnakeApiValue(
      params['reason'],
      DailyOutfitShortageReason.values,
    );
    if (reason == null) return null;
    final felt = params['felt_temperature_c'];
    return DailyOutfitShortage(
      reason: reason,
      need: reason == DailyOutfitShortageReason.temperature
          ? enumFromSnakeApiValue(params['need'], DailyOutfitNeed.values)
          : null,
      feltTemperatureC: felt is num ? felt.toDouble() : null,
    );
  }
}
