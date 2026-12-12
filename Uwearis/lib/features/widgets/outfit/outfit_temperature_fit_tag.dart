import 'package:flutter/material.dart';

import '../../../data/outfit.dart';
import '../../../data/temperature_fit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/cards/category_tag.dart';

/// How a daily option misses the day's temperature, for the top-left corner
/// of its photo (Home's Today's Outfit card, Today's Outfit): "May feel
/// cold / warm" when only near it; "May be too cold / warm" when outside it,
/// which only the user's own pinned outfit can be. Nothing for a
/// comfortable option, an unknown fit, or a near one without a direction.
class OutfitTemperatureFitTag extends StatelessWidget {
  final Outfit outfit;

  const OutfitTemperatureFitTag({super.key, required this.outfit});

  static String? labelFor(AppLocalizations l10n, Outfit outfit) {
    return switch (outfit.temperatureFit) {
      TemperatureFit.near => switch (outfit.temperatureHint) {
        TemperatureHint.mayFeelCold => l10n.dailyOutfitMayFeelCold,
        TemperatureHint.mayFeelWarm => l10n.dailyOutfitMayFeelWarm,
        null => null,
      },
      TemperatureFit.outside => switch (outfit.temperatureHint) {
        TemperatureHint.mayFeelCold => l10n.dailyOutfitMayBeTooCold,
        TemperatureHint.mayFeelWarm => l10n.dailyOutfitMayBeTooWarm,
        null => l10n.dailyOutfitMayNotSuitTemperature,
      },
      TemperatureFit.comfortable || null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final label = labelFor(AppLocalizations.of(context), outfit);
    if (label == null) return const SizedBox.shrink();
    return CategoryTag(
      label: label,
      icon: switch (outfit.temperatureHint) {
        TemperatureHint.mayFeelCold => Icons.ac_unit_rounded,
        TemperatureHint.mayFeelWarm => Icons.wb_sunny_outlined,
        null => Icons.thermostat_rounded,
      },
      variant: CategoryTagVariant.header,
    );
  }
}
