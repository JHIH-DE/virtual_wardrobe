import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/cards/card_corner_badge.dart';
import '../common/images/app_image.dart';
import '../garment/garment_image.dart';
import '../outfit/outfit_image.dart';

/// The message field's attachments: equal thumbnails in one row that scrolls
/// sideways, each with its own remove badge.
class AssistantAttachmentStrip extends StatelessWidget {
  final List<AssistantAttachment> attachments;
  final ValueChanged<AssistantAttachment> onRemove;

  const AssistantAttachmentStrip({
    super.key,
    required this.attachments,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AssistantAttachmentThumbnail.size,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: attachments.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final attachment = attachments[index];
          return AssistantAttachmentThumbnail(
            key: ObjectKey(attachment),
            attachment: attachment,
            onRemove: () => onRemove(attachment),
          );
        },
      ),
    );
  }
}

/// One attachment's square picture, in the message field and in a sent
/// message; one that is gone says so.
class AssistantAttachmentThumbnail extends StatelessWidget {
  static const double size = 88;

  final AssistantAttachment attachment;

  /// Null hides the remove badge.
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  const AssistantAttachmentThumbnail({
    super.key,
    required this.attachment,
    this.onRemove,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = switch (attachment) {
      AssistantPhotoAttachment() => l10n.assistantAttachmentPhoto,
      AssistantGarmentAttachment(:final garment) =>
        garment.name ?? l10n.navCloset,
      AssistantOutfitAttachment(:final outfit) =>
        outfit.name ?? l10n.navOutfits,
      AssistantDeletedAttachment() => l10n.assistantAttachmentDeleted,
    };
    return SizedBox.square(
      dimension: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              image: true,
              button: onTap != null,
              label: name,
              excludeSemantics: true,
              onTap: onTap,
              child: GestureDetector(
                onTap: onTap,
                child: ColoredBox(
                  color: AppColors.interactiveArea,
                  child: _buildImage(context, l10n),
                ),
              ),
            ),
            // Accent: what the user picked, apart from the reply's cards.
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppDimens.cardRadius),
                  border: attachment is AssistantDeletedAttachment
                      ? Border.all(color: AppColors.borderSubtle)
                      : Border.all(color: AppColors.accentOutline, width: 1.5),
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: 4,
                right: 4,
                child: Semantics(
                  container: true,
                  button: true,
                  label: l10n.assistantRemoveAttachment(name),
                  child: CardCornerBadge.photoOverlay(
                    icon: Icons.close,
                    onTap: onRemove,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context, AppLocalizations l10n) {
    final decodeSize = (size * 2 * MediaQuery.devicePixelRatioOf(context))
        .round();
    return switch (attachment) {
      AssistantPhotoAttachment(:final path, :final image) => AppImage(
        url: path ?? image?.url,
        cacheKey: path == null ? image?.cacheKey : null,
        memCacheWidth: decodeSize,
      ),
      AssistantGarmentAttachment(:final garment) => GarmentImage(
        url: garment.image?.url,
        garmentId: garment.id,
        cacheKey: garment.image?.cacheKey,
        memCacheWidth: decodeSize,
        fit: BoxFit.contain,
      ),
      AssistantOutfitAttachment(:final outfit) => OutfitImage(
        imageUrl: outfit.image?.url ?? '',
        groupId: outfit.groupId,
        outfitId: outfit.id,
        cacheKey: outfit.image?.cacheKey,
        alignment: Alignment.topCenter,
        garmentIds: outfit.garmentIds,
      ),
      AssistantDeletedAttachment() => Padding(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              l10n.assistantAttachmentDeleted,
              style: AppTextStyle.regular13.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    };
  }
}
