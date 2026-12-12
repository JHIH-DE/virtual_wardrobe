import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/date_locale.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/buttons/action_button.dart';
import '../common/buttons/text_action_bar.dart';
import '../common/cards/category_tag.dart';
import '../common/overlays/app_dialog.dart';
import '../common/overlays/preview_dialog.dart';
import 'outfit_image.dart';

enum PlannedOutfitAction { viewDetails, change, remove }

/// The outfit planned for [pin]'s day. Change / Remove only while
/// [canChange]; resolves to the tapped action, or null when closed.
Future<PlannedOutfitAction?> showPlannedOutfitDialog(
  BuildContext context, {
  required DailyOutfitPin pin,
  required bool canChange,
}) {
  return showDialog<PlannedOutfitAction>(
    context: context,
    builder: (_) => _PlannedOutfitDialog(pin: pin, canChange: canChange),
  );
}

class _PlannedOutfitDialog extends StatelessWidget {
  final DailyOutfitPin pin;
  final bool canChange;

  const _PlannedOutfitDialog({required this.pin, required this.canChange});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final outfit = pin.outfit;
    void close(PlannedOutfitAction action) => Navigator.of(context).pop(action);
    return PreviewDialog(
      imageAspectRatio: 3 / 4,
      imageBackground: AppColors.surface,
      image: OutfitImage(
        imageUrl: outfit.imageUrl,
        groupId: outfit.groupId,
        outfitId: outfit.id,
        cacheKey: outfit.resultImageCacheKey,
        garmentIds: outfit.garmentIds,
        alignment: Alignment.topCenter,
        noImageLabel: l10n.noImage,
        errorLabel: l10n.failedToLoad,
      ),
      children: [
        CategoryTag(
          label: DateFormat.MMMEd(dateLocaleOf(context)).format(pin.date),
          icon: Icons.event_outlined,
        ),
        const SizedBox(height: 10),
        Text(outfit.name ?? l10n.myOutfit, style: AppTextStyle.bold20),
        if (pin.isUnavailable) ...[
          const SizedBox(height: 6),
          Text(
            l10n.calendarPinUnavailable,
            style: AppTextStyle.regular14.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 20),
        ActionButton(
          label: l10n.viewDetails,
          onPressed: () => close(PlannedOutfitAction.viewDetails),
        ),
        if (canChange) ...[
          const SizedBox(height: 8),
          TextActionBar(
            actions: [
              TextAction(
                icon: Icons.swap_horiz,
                label: l10n.changeOutfit,
                onPressed: () => close(PlannedOutfitAction.change),
              ),
              TextAction(
                icon: Icons.event_busy_outlined,
                label: l10n.remove,
                onPressed: () => close(PlannedOutfitAction.remove),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        AppDialog.secondaryButton(
          MaterialLocalizations.of(context).closeButtonLabel,
          () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
