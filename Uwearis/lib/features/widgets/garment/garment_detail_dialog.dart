import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/garment_service.dart';
import '../../../data/garment.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/app_divider.dart';
import '../common/buttons/action_button.dart';
import '../common/cards/category_tag.dart';
import '../common/overlays/app_dialog.dart';
import '../common/overlays/dialog_glass_panel.dart';
import '../common/overlays/error_dialog.dart';
import '../common/overlays/inline_error_text.dart';
import 'garment_image.dart';

/// Tap-anywhere-to-close garment summary dialog. A soft-deleted garment also
/// gets "Add Back to Closet", which wins the gesture arena over the close
/// tap. [show] resolves to the restored [Garment], or null otherwise.
class GarmentDetailDialog extends StatefulWidget {
  final Garment garment;

  /// Adds View Details (not for a soft-deleted garment): the dialog closes,
  /// then this runs — the caller pushes Garment Details over its own page.
  final VoidCallback? onViewDetails;

  const GarmentDetailDialog({
    super.key,
    required this.garment,
    this.onViewDetails,
  });

  static Future<Garment?> show(
    BuildContext context,
    Garment garment, {
    VoidCallback? onViewDetails,
  }) {
    return showDialog<Garment>(
      context: context,
      builder: (_) =>
          GarmentDetailDialog(garment: garment, onViewDetails: onViewDetails),
    );
  }

  @override
  State<GarmentDetailDialog> createState() => _GarmentDetailDialogState();
}

class _GarmentDetailDialogState extends State<GarmentDetailDialog> {
  bool _restoring = false;

  Future<void> _restore() async {
    final id = widget.garment.id;
    if (_restoring || id == null) return;
    setState(() => _restoring = true);
    try {
      final restored = await GarmentService().restoreGarment(id);
      if (!mounted) return;
      Navigator.of(context).pop(restored);
    } on AuthExpiredException {
      if (!mounted) return;
      Navigator.of(context).pop();
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
      if (mounted) setState(() => _restoring = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _restoring = false);
      showErrorDialog(
        context,
        message: AppLocalizations.of(context).failedToRestoreGarment,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final garment = widget.garment;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      child: DialogGlassPanel(
        borderRadius: BorderRadius.circular(AppDimens.dialogRadius),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).pop(),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.pageBackground,
                      border: Border.all(color: AppColors.borderSubtle),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: GarmentImage(
                      url: garment.imageUrl,
                      garmentId: garment.id,
                      cacheKey: garment.imageCacheKey,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                CategoryTag(label: garment.category.localizedLabel(context)),
                const SizedBox(height: 10),
                Text(garment.name, style: AppTextStyle.bold20),
                if (garment.color != null && garment.color!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    garment.color!,
                    style: AppTextStyle.regular14.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (garment.price != null) ...[
                  const AppDivider(topSpacing: 14, bottomSpacing: 12),
                  _detailRow(
                    l10n.price,
                    '\$${garment.price!.toStringAsFixed(0)}',
                  ),
                  const AppDivider(topSpacing: 12, bottomSpacing: 16),
                ] else if (_showsViewDetails)
                  const SizedBox(height: 20),
                if (_showsViewDetails) ...[
                  ActionButton(
                    label: l10n.viewDetails,
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onViewDetails!();
                    },
                  ),
                  const SizedBox(height: 12),
                  AppDialog.secondaryButton(
                    MaterialLocalizations.of(context).closeButtonLabel,
                    () => Navigator.of(context).pop(),
                  ),
                ],
                if (garment.isDeleted) ...[
                  InlineErrorText(
                    message: l10n.garmentRemovedFromClosetNotice,
                    padding: const EdgeInsets.only(bottom: 12),
                  ),
                  ActionButton(
                    label: l10n.addBackToCloset,
                    onPressed: _restoring ? null : _restore,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool get _showsViewDetails =>
      widget.onViewDetails != null &&
      widget.garment.id != null &&
      !widget.garment.isDeleted;

  Widget _detailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyle.bold14),
        const SizedBox(width: 8),
        Container(width: 1, height: 14, color: AppColors.borderSubtle),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: AppTextStyle.regular14.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
