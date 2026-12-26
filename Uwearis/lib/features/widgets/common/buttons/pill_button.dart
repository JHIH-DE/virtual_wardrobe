import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_glass.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/editorial_typography.dart';

/// How a [PillButton] is coloured.
enum PillButtonVariant {
  /// A frosted white pill with its icon and label in [AppColors.accent]:
  /// section-level actions and call-outs on a photo (Explore's Read). It
  /// never competes with the screen's primary action.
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
    final glass = enabled && !editorial;
    final background = !enabled
        ? AppColors.borderSubtle
        : editorial
        ? AppColors.primary
        : highContrast
        ? AppColors.surface
        : Colors.transparent;
    final foreground = !enabled
        ? AppColors.hintText
        : editorial
        ? AppColors.textOnPrimary
        : AppColors.accent;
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
    final filled = CustomPaint(
      painter: glass ? const _OuterShadowPainter() : null,
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          enabled: glass && !highContrast,
          filter: AppGlass.pillBlur,
          child: DecoratedBox(
            decoration: glass && !highContrast
                ? const BoxDecoration(color: AppColors.pillFill)
                : const BoxDecoration(),
            child: CustomPaint(
              foregroundPainter: glass
                  ? _GlassRimPainter(highContrast: highContrast)
                  : null,
              child: pill,
            ),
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

/// A stadium's hairline, plus white highlights fading in from its top and
/// bottom edges (dropped under Increase Contrast).
class _GlassRimPainter extends CustomPainter {
  final bool highContrast;

  const _GlassRimPainter({required this.highContrast});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    RRect stadium(double inset) {
      final r = rect.deflate(inset);
      return RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    }

    canvas.drawRRect(
      stadium(highContrast ? 0.5 : 0.25),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = highContrast ? 1 : 0.5
        ..color = highContrast
            ? AppColors.glassRimHighContrast
            : AppColors.glassActionDiscRim,
    );
    if (highContrast) return;
    const highlight = AppColors.glassEdgeHighlight;
    final clear = highlight.withValues(alpha: 0);
    canvas.drawRRect(
      stadium(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [highlight, clear, clear, highlight.withValues(alpha: 0.6)],
          stops: const [0, 0.35, 0.7, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassRimPainter oldDelegate) =>
      oldDelegate.highContrast != highContrast;
}

/// A soft drop shadow kept outside the stadium: the fill is translucent, so a
/// plain [BoxShadow] would grey it from underneath.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stadium = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(size.height / 2),
        ),
      );
    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect((Offset.zero & size).inflate(16)),
          stadium,
        ),
      )
      ..drawPath(
        stadium.shift(const Offset(0, 2)),
        Paint()
          ..color = AppColors.shadowResting
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter oldDelegate) => false;
}
