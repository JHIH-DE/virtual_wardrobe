import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';

/// Circular icon badge for a card corner. The tap target is padded out to
/// [hitTargetSize] (default: `max(size, AppDimens.minTouchTarget)` square);
/// set [discAlignment] to the anchored corner so the padding grows inward.
/// The default drop shadow suits photos; pass [border] and
/// `boxShadow: const []` for a flat badge on a plain card.
class CardCornerBadge extends StatelessWidget {
  final IconData icon;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Alignment discAlignment;
  final Size? hitTargetSize;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;

  const CardCornerBadge({
    super.key,
    required this.icon,
    this.backgroundColor = AppColors.surface,
    this.iconColor = AppColors.icon,
    this.onTap,
    this.size = 24,
    this.iconSize = 14,
    this.discAlignment = Alignment.center,
    this.hitTargetSize,
    this.border,
    this.boxShadow,
  });

  /// A badge floating on a photo: translucent white, a hairline rim, no
  /// shadow, a 36 disc with a 20 glyph in the top-right of its tap target.
  /// The resting [iconColor] is [AppColors.iconSubtle]; an active state
  /// passes its own.
  const CardCornerBadge.photoOverlay({
    super.key,
    required this.icon,
    this.iconColor = AppColors.iconSubtle,
    this.onTap,
    this.discAlignment = Alignment.topRight,
  }) : backgroundColor = AppColors.surfaceTranslucent,
       size = 36,
       iconSize = 20,
       hitTargetSize = null,
       border = const Border.fromBorderSide(
         BorderSide(color: AppColors.borderSubtle),
       ),
       boxShadow = const [];

  @override
  Widget build(BuildContext context) {
    final target =
        hitTargetSize ?? Size.square(math.max(size, AppDimens.minTouchTarget));
    // Increase Contrast: a translucent badge over a photo turns opaque.
    final highContrast = MediaQuery.highContrastOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.fromSize(
        size: target,
        child: Align(
          alignment: discAlignment,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: highContrast && backgroundColor.a < 1
                  ? backgroundColor.withValues(alpha: 1)
                  : backgroundColor,
              shape: BoxShape.circle,
              border: highContrast && border != null
                  ? Border.all(color: AppColors.glassRimHighContrast)
                  : border,
              boxShadow:
                  boxShadow ??
                  [BoxShadow(color: AppColors.shadowSoft, blurRadius: 4)],
            ),
            child: Icon(icon, size: iconSize, color: iconColor),
          ),
        ),
      ),
    );
  }
}
