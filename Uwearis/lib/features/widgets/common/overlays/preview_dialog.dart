import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import 'dialog_glass_panel.dart';

/// Tap-anywhere-to-close summary dialog of one item (a garment, a planned
/// outfit): [image] on top, then [children]. Buttons in [children] win the
/// gesture arena over the close tap.
class PreviewDialog extends StatelessWidget {
  final Widget image;
  final double imageAspectRatio;

  /// Fills the image frame behind [image].
  final Color imageBackground;
  final List<Widget> children;

  const PreviewDialog({
    super.key,
    required this.image,
    required this.children,
    this.imageAspectRatio = 1,
    this.imageBackground = AppColors.pageBackground,
  });

  @override
  Widget build(BuildContext context) {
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
                  aspectRatio: imageAspectRatio,
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: imageBackground,
                      border: Border.all(color: AppColors.borderSubtle),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: image,
                  ),
                ),
                const SizedBox(height: 16),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
