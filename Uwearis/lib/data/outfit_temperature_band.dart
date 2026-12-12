import '../l10n/generated/app_localizations.dart';
import 'outfit.dart';

/// The backend's fixed temperature bands (`TEMPERATURE_BANDS`, the `key`s
/// of `GET /daily_outfits/temperature-coverage`), each `[minC, maxC)`; a
/// null end is open.
enum OutfitTemperatureBand {
  freezing('freezing', null, 0),
  cold('cold', 0, 10),
  chilly('chilly', 10, 15),
  cool('cool', 15, 20),
  mild('mild', 20, 25),
  warm('warm', 25, 29),
  hot('hot', 29, null);

  final String apiValue;
  final int? minC;
  final int? maxC;

  const OutfitTemperatureBand(this.apiValue, this.minC, this.maxC);

  static OutfitTemperatureBand? fromApiValue(String? value) {
    for (final b in values) {
      if (b.apiValue == value) return b;
    }
    return null;
  }

  /// The band holding a real air temperature [c].
  static OutfitTemperatureBand forTemperature(double c) {
    for (final b in values) {
      if ((b.minC == null || c >= b.minC!) && (b.maxC == null || c < b.maxC!)) {
        return b;
      }
    }
    return values.last;
  }

  /// A single temperature inside the band, for backends that predate
  /// `temperature_band` and only read `temperature_c`. An open end counts
  /// 3°C wide, like the backend's band points.
  double get representativeC {
    final lo = minC ?? maxC! - 3;
    final hi = maxC ?? minC! + 3;
    return (lo + hi) / 2;
  }

  String rangeLabel(AppLocalizations l10n) =>
      temperatureRangeLabel(l10n, minC, maxC);

  /// "Mild · 20–25°C".
  String labelWithRange(AppLocalizations l10n) =>
      '${label(l10n)} · ${rangeLabel(l10n)}';

  /// Whether [outfit] counts in this band: the backend's
  /// [Outfit.temperatureBands] when sent (the classification Insights
  /// counts), else — an older backend — whether its range reaches into the
  /// band at all. An outfit with no range, or an empty one, suits none.
  bool includes(Outfit outfit) {
    final bands = outfit.temperatureBands;
    if (bands != null) return bands.contains(this);
    final min = outfit.suitableTempMinC;
    final max = outfit.suitableTempMaxC;
    if (min == null && max == null) return false;
    if (min != null && max != null && min >= max) return false;
    final startsBeforeBandEnds = min == null || maxC == null || min < maxC!;
    final endsAfterBandStarts = max == null || minC == null || max > minC!;
    return startsBeforeBandEnds && endsAfterBandStarts;
  }

  String label(AppLocalizations l10n) => switch (this) {
    freezing => l10n.temperatureBandNameFreezing,
    cold => l10n.temperatureBandNameCold,
    chilly => l10n.temperatureBandNameChilly,
    cool => l10n.temperatureBandNameCool,
    mild => l10n.temperatureBandNameMild,
    warm => l10n.temperatureBandNameWarm,
    hot => l10n.temperatureBandNameHot,
  };
}

/// "Below 0°C", "15–20°C", "29°C and above"; a null end is open.
String temperatureRangeLabel(AppLocalizations l10n, num? min, num? max) {
  if (min == null && max != null) {
    return l10n.temperatureBandBelow(_formatDegrees(max));
  }
  if (max == null && min != null) {
    return l10n.temperatureBandAbove(_formatDegrees(min));
  }
  return l10n.temperatureBandRange(
    _formatDegrees(min ?? 0),
    _formatDegrees(max ?? 0),
  );
}

String _formatDegrees(num value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
