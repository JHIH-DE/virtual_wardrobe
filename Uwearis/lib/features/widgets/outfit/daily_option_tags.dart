import 'package:flutter/material.dart';

import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/cards/category_tag.dart';
import 'outfit_temperature_fit_tag.dart';

/// The tags on a daily option's photo (Home's Today's Outfit card, Today's
/// Outfit): "Planned" on the day's pinned outfit, then how it fits the
/// day's temperature. Nothing when neither applies.
class DailyOptionTags extends StatelessWidget {
  final Outfit outfit;

  const DailyOptionTags({super.key, required this.outfit});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fit = OutfitTemperatureFitTag.labelFor(l10n, outfit) != null;
    if (!outfit.isPinned && !fit) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (outfit.isPinned)
          CategoryTag(
            label: l10n.dailyOutfitPlanned,
            icon: Icons.event_outlined,
            variant: CategoryTagVariant.header,
          ),
        if (fit) OutfitTemperatureFitTag(outfit: outfit),
      ],
    );
  }
}
