import 'package:flutter/material.dart';

import '../../../data/outfit.dart';
import '../../../data/temperature_fit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/cards/category_tag.dart';

/// "May feel cold" / "May feel warm" on a daily option that is only near
/// the day's temperature, for the top-left corner of its photo (Home's
/// Today's Outfit card, Today's Outfit). Nothing for a comfortable option,
/// or when the fit or its direction is unknown.
class OutfitTemperatureFitTag extends StatelessWidget {
  final Outfit outfit;

  const OutfitTemperatureFitTag({super.key, required this.outfit});

  static String? labelFor(AppLocalizations l10n, Outfit outfit) {
    if (outfit.temperatureFit != TemperatureFit.near) return null;
    return switch (outfit.temperatureHint) {
      TemperatureHint.mayFeelCold => l10n.dailyOutfitMayFeelCold,
      TemperatureHint.mayFeelWarm => l10n.dailyOutfitMayFeelWarm,
      null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final label = labelFor(AppLocalizations.of(context), outfit);
    if (label == null) return const SizedBox.shrink();
    return CategoryTag(
      label: label,
      icon: outfit.temperatureHint == TemperatureHint.mayFeelCold
          ? Icons.ac_unit_rounded
          : Icons.wb_sunny_outlined,
      variant: CategoryTagVariant.header,
    );
  }
}
