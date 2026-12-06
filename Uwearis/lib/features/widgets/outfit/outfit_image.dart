import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_durations.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/services/outfit_service.dart';
import '../../../core/utils/image_cache_bust.dart';
import '../../../data/outfit.dart';
import '../common/images/refreshable_network_image.dart';
import 'outfit_garment_collage.dart';

/// A freshly-signed image URL for the outfit.
Future<String> fetchFreshOutfitImageUrl(int groupId, int outfitId) async {
  final outfit = await OutfitService().getOutfit(groupId, outfitId);
  return outfit.imageUrl;
}

/// Renders an outfit's image, self-healing once on load failure by
/// refetching the outfit from the backend for a freshly-signed URL.
class OutfitImage extends StatelessWidget {
  final String imageUrl;
  final int groupId;
  final int outfitId;

  /// The outfit's backend-derived `result_image_cache_key`; prefer it over
  /// the local version-counter key wherever one is available.
  final String? cacheKey;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final double borderRadius;
  final String? noImageLabel;
  final String? errorLabel;
  final Widget Function(BuildContext context)? placeholderBuilder;

  /// Shown as a [OutfitGarmentCollage] when there's no image (a Manual
  /// outfit); empty keeps the no-image placeholder.
  final List<int> garmentIds;

  const OutfitImage({
    super.key,
    required this.imageUrl,
    required this.groupId,
    required this.outfitId,
    this.cacheKey,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius = 0,
    this.noImageLabel,
    this.errorLabel,
    this.placeholderBuilder,
    this.garmentIds = const [],
  });

  Widget _fallback(IconData icon, String? label) {
    return Container(
      width: width,
      height: height,
      color: AppColors.surface,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 32, color: AppColors.icon),
            if (label != null) ...[
              const SizedBox(height: 6),
              Text(
                label,
                style: AppTextStyle.regular12.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keyed by outfit id, not URL: every fetch re-signs the URL. The version
    // suffix catches a regenerate overwriting the image in place. The
    // backend's own key, when available, takes priority over that fallback.
    final key = imageCacheKey(cacheKey, outfitImageVersionedCacheKey(outfitId));
    final image = imageUrl.isEmpty
        ? (garmentIds.isNotEmpty
              ? OutfitGarmentCollage(garmentIds: garmentIds)
              : _fallback(Icons.image_outlined, noImageLabel))
        : RefreshableNetworkImage(
            key: ValueKey(key),
            imageUrl: imageUrl,
            cacheKey: key,
            width: width,
            height: height,
            fit: fit,
            alignment: alignment,
            placeholderBuilder:
                placeholderBuilder ??
                (_) => Container(color: AppColors.surface),
            fadeInDuration: AppDurations.standard,
            errorLabel: errorLabel,
            onRefreshUrl: () => fetchFreshOutfitImageUrl(groupId, outfitId),
          );

    if (borderRadius > 0) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: image,
      );
    }
    return image;
  }
}
