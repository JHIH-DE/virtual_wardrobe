import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/editorial_typography.dart';
import 'glass_fill.dart';

/// How an [AccentPillButton] is coloured.
enum AccentPillButtonVariant {
  /// The app's accent: section-level call-outs everywhere else.
  accent,

  /// Near-black ink: a call to action inside Explore's magazine (The Edit),
  /// which keeps to its editorial palette.
  editorial,
}

/// Glossy accent pill for section-level call-outs. Disabled, it takes the
/// same grey fill + hint label as a disabled [ActionButton] primary.
///
/// The tap target is padded to [AppDimens.minTouchTarget] beyond the
/// [pillHeight] pill, since several call sites are AI triggers.
///
/// [disabledMessage] shows above a disabled pill.
class AccentPillButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final String? disabledMessage;
  final AccentPillButtonVariant variant;

  /// Visible pill height at default text scale.
  static const double pillHeight = 36;

  const AccentPillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.enabled = true,
    this.disabledMessage,
    this.variant = AccentPillButtonVariant.accent,
  });

  @override
  Widget build(BuildContext context) {
    final background = !enabled
        ? AppColors.borderSubtle
        : variant == AccentPillButtonVariant.editorial
        ? AppColors.primary
        : AppColors.accent;
    final foreground = enabled ? AppColors.textOnPrimary : AppColors.hintText;
    final glossy = enabled && variant == AccentPillButtonVariant.accent;
    final radius = BorderRadius.circular(AppDimens.pillRadius);
    final pill = TextButton(
      onPressed: enabled ? onPressed : null,
      style: TextButton.styleFrom(
        foregroundColor: foreground,
        backgroundColor: glossy ? Colors.transparent : background,
        disabledForegroundColor: foreground,
        disabledBackgroundColor: background,
        minimumSize: const Size(0, pillHeight),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      child: Text(
        label,
        style:
            (variant == AccentPillButtonVariant.editorial
                    ? EditorialTypography.cta.style
                    : AppTextStyle.bold14)
                .copyWith(color: foreground),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    final button = GestureDetector(
      // Near-misses around the pill; direct hits still go to the button.
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onPressed : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppDimens.minTouchTarget),
        child: Center(
          widthFactor: 1,
          child: GlassFill(
            color: background,
            borderRadius: radius,
            glossy: glossy,
            child: pill,
          ),
        ),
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
