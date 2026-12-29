import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/selection_check_dot.dart';
import 'outfit_image.dart';
import 'outfit_title.dart';

class OutfitCard extends StatelessWidget {
  final Outfit outfit;
  final String? groupName;
  final VoidCallback onTap;

  /// Null shows no selection mark.
  final bool? isSelected;

  const OutfitCard({
    super.key,
    required this.outfit,
    this.groupName,
    required this.onTap,
    this.isSelected,
  });

  /// Same title as Outfit Details shows.
  String _label(AppLocalizations l10n) => outfitDisplayTitle(
    l10n,
    groupName: groupName,
    name: outfit.name,
    seasons: outfit.seasons,
    style: outfit.style,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: AppDimens.outfitCardHeight,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowResting,
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          foregroundDecoration: isSelected ?? false
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AppDimens.cardRadius),
                  border: Border.all(color: AppColors.borderStrong, width: 1.5),
                )
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      OutfitImage(
                        imageUrl: outfit.imageUrl,
                        groupId: outfit.groupId,
                        outfitId: outfit.id,
                        cacheKey: outfit.resultImageCacheKey,
                        garmentIds: outfit.garmentIds,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        noImageLabel: l10n.noImage,
                        errorLabel: l10n.failedToLoad,
                      ),
                      if (isSelected != null)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: SelectionCheckDot(selected: isSelected!),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Text(
                    _label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.bold14.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
