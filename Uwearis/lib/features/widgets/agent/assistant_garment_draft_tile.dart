import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../data/assistant.dart';
import '../../../data/garment.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/adaptive_side_layout.dart';
import '../common/buttons/pill_button.dart';
import '../common/cards/app_card_shell.dart';
import '../common/images/app_image.dart';

/// A photo the assistant analysed: its cut-out and what was recognised, with
/// the step that checks it and adds it to the closet, or what became of it.
class AssistantGarmentDraftTile extends StatelessWidget {
  final AssistantGarmentDraft draft;
  final VoidCallback onReview;
  final ValueChanged<int> onOpenGarment;

  const AssistantGarmentDraftTile({
    super.key,
    required this.draft,
    required this.onReview,
    required this.onOpenGarment,
  });

  static const double _imageSize = 72;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final category = draft.category == null
        ? null
        : GarmentCategoryX.fromApiValue(
            draft.category!,
          ).localizedLabel(context);
    final note = switch (draft.status) {
      AssistantGarmentDraftStatus.ready => l10n.assistantDraftNotAdded,
      AssistantGarmentDraftStatus.added => l10n.assistantDraftAdded,
      AssistantGarmentDraftStatus.expired => l10n.assistantDraftExpired,
      AssistantGarmentDraftStatus.unknown => null,
    };
    final garmentId = draft.garmentId;
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          draft.name ?? category ?? l10n.assistantAttachmentPhoto,
          style: AppTextStyle.bold14,
        ),
        if (draft.name != null && category != null) _caption(category),
        if (note != null) _caption(note),
      ],
    );
    return AppCardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (draft.image case final image?)
            AdaptiveSideLayout(
              side: _buildImage(context, image),
              content: texts,
              sideEdge: AdaptiveSide.leading,
              gap: AppDimens.cardSpacing,
              stackedGap: 8,
            )
          else
            texts,
          if (draft.status == AssistantGarmentDraftStatus.ready) ...[
            const SizedBox(height: 12),
            PillButton(
              icon: LucideIcons400.pencil,
              label: l10n.assistantDraftReview,
              onPressed: onReview,
            ),
          ] else if (draft.status == AssistantGarmentDraftStatus.added &&
              garmentId != null) ...[
            const SizedBox(height: 12),
            PillButton(
              icon: LucideIcons400.arrowRight,
              label: l10n.assistantOpenGarment,
              onPressed: () => onOpenGarment(garmentId),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildImage(BuildContext context, AssistantImage image) =>
      SizedBox.square(
        dimension: _imageSize,
        child: AppImage(
          url: image.url,
          cacheKey: image.cacheKey,
          memCacheWidth: (_imageSize * MediaQuery.devicePixelRatioOf(context))
              .round(),
          fit: BoxFit.contain,
        ),
      );

  Widget _caption(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      text,
      style: AppTextStyle.regular13.copyWith(color: AppColors.textSecondary),
    ),
  );
}
