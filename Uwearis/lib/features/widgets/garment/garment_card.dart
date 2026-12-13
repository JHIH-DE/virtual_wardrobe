import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_durations.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/garment.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/cards/category_tag.dart';
import 'garment_image.dart';

class GarmentCard extends StatelessWidget {
  final Garment garment;
  final bool isSelected;
  final bool showSelectionIndicator;
  final VoidCallback? onTap;

  const GarmentCard({
    super.key,
    required this.garment,
    this.isSelected = false,
    this.showSelectionIndicator = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cardColor = isSelected ? AppColors.pageBackground : AppColors.surface;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: AppDimens.garmentCardHeight,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadowResting,
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          // Foreground, so the opaque fills inside don't cover it.
          foregroundDecoration: isSelected
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AppDimens.cardRadius),
                  border: Border.all(color: AppColors.borderStrong, width: 1.5),
                )
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        color: cardColor,
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: GarmentImage(
                            url: garment.imageUrl,
                            garmentId: garment.id,
                            cacheKey: garment.imageCacheKey,
                            width: double.infinity,
                            memCacheWidth: 360,
                            fit: BoxFit.contain,
                            borderRadius: 0,
                          ),
                        ),
                      ),
                      if (!garment.isOwned || garment.isHidden)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 4,
                            children: [
                              if (!garment.isOwned)
                                CategoryTag(
                                  label: AppLocalizations.of(
                                    context,
                                  ).notOwnedTag,
                                ),
                              if (garment.isHidden)
                                CategoryTag(
                                  label: AppLocalizations.of(context).hiddenTag,
                                ),
                            ],
                          ),
                        ),
                      if (showSelectionIndicator)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: AnimatedContainer(
                            duration: AppDurations.fast,
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.accent
                                  : AppColors.surface,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.shadowResting,
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check,
                                    color: AppColors.textOnPrimary,
                                    size: 14,
                                  )
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(height: 1, color: AppColors.borderSubtle),
                Container(
                  constraints: const BoxConstraints(
                    minHeight: AppDimens.garmentCardInfoHeight,
                  ),
                  color: cardColor,
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        garment.name,
                        style: AppTextStyle.bold14,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (garment.color != null && garment.color!.isNotEmpty)
                        Text(
                          garment.color!,
                          style: AppTextStyle.regular14.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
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
