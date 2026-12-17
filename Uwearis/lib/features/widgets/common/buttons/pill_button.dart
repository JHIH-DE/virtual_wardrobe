import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/editorial_typography.dart';

/// How a [PillButton] is coloured.
enum PillButtonVariant {
  /// A frosted white pill with a dark label: section-level actions and
  /// call-outs on a photo (Explore's Read). It never competes with the
  /// screen's primary action.
  standard,

  /// Near-black ink: a call to action inside Explore's magazine (The Edit),
  /// which keeps to its editorial palette.
  editorial,
}

/// Icon + label pill for section-level actions. Disabled, it takes the same
/// grey fill + hint label as a disabled [ActionButton] primary.
///
/// The tap target is padded to [AppDimens.minTouchTarget] beyond the
/// [pillHeight] pill, since several call sites are AI triggers.
///
/// [disabledMessage] shows above a disabled pill.
class PillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final String? disabledMessage;
  final PillButtonVariant variant;

  /// Before the label.
  final IconData icon;

  /// Visible pill height at default text scale.
  static const double pillHeight = 36;

  const PillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.enabled = true,
    this.disabledMessage,
    this.variant = PillButtonVariant.standard,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final editorial = variant == PillButtonVariant.editorial;
    final highContrast = MediaQuery.highContrastOf(context);
    final background = !enabled
        ? AppColors.borderSubtle
        : editorial
        ? AppColors.primary
        : highContrast
        ? AppColors.surface
        : AppColors.pillFill;
    final foreground = !enabled
        ? AppColors.hintText
        : editorial
        ? AppColors.textOnPrimary
        : AppColors.pillForeground;
    final outlined = enabled && !editorial;
    final labelText = Text(
      label,
      style: (editorial ? EditorialTypography.cta.style : AppTextStyle.bold14)
          .copyWith(color: foreground),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final radius = BorderRadius.circular(AppDimens.pillRadius);
    final pill = TextButton(
      onPressed: enabled ? onPressed : null,
      style: TextButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: background,
        disabledForegroundColor: foreground,
        disabledBackgroundColor: background,
        minimumSize: const Size(0, pillHeight),
        padding: const EdgeInsets.only(left: 14, right: 18),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Flexible(child: labelText),
        ],
      ),
    );
    // Always the same tree, so toggling enabled keeps the button's state.
    final filled = DecoratedBox(
      decoration: outlined
          ? BoxDecoration(
              borderRadius: radius,
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadowFaint,
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            )
          : const BoxDecoration(),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: outlined
            ? BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: highContrast
                      ? AppColors.glassRimHighContrast
                      : AppColors.borderSubtle,
                ),
              )
            : const BoxDecoration(),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            enabled: outlined && !highContrast,
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: pill,
          ),
        ),
      ),
    );

    final button = GestureDetector(
      // Near-misses around the pill; direct hits still go to the button.
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onPressed : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppDimens.minTouchTarget),
        child: Center(widthFactor: 1, child: filled),
      ),
    );

    final message = disabledMessage;
    if (enabled || message == null) return button;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyle.regular13.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 8),
        button,
      ],
    );
  }
}
