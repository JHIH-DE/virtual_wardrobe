import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_glass.dart';

/// The translucent disc behind a toolbar / page-sheet header action glyph.
/// Visual only — [ActionDiscButton] adds the tap target. Size the [child]
/// glyph to [iconSize]. A child wider than the disc (a label) stretches it
/// into a pill of the same height and finish.
class ActionDisc extends StatelessWidget {
  static const double size = 40;
  static const double iconSize = 22;

  /// How far a [AppDimens.toolbarHeight] tap box sits from the screen /
  /// sheet edge so its disc lands 20 from that edge, as on iOS.
  static const double edgeInset = 20 - (AppDimens.toolbarHeight - size) / 2;

  // A circle at [size] x [size]; the ends of a wider pill.
  static const _radius = BorderRadius.all(Radius.circular(size / 2));

  final Widget child;

  const ActionDisc({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    return CustomPaint(
      painter: const _OuterShadowPainter(),
      child: Container(
        constraints: const BoxConstraints(
          minWidth: size,
          minHeight: size,
          maxHeight: size,
        ),
        decoration: BoxDecoration(
          borderRadius: _radius,
          color: highContrast ? AppColors.glassDiscHighContrast : null,
          gradient: highContrast ? null : AppGlass.actionDiscFill,
          border: Border.all(
            color: highContrast
                ? AppColors.glassRimHighContrast
                : AppColors.glassActionDiscRim,
            width: 0.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.surface,
                    Colors.transparent,
                    Colors.transparent,
                    AppColors.surface,
                  ],
                  stops: [0, 0.3, 0.7, 1],
                ).createShader(bounds),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: _radius,
                    border: Border.all(color: AppColors.surface),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// A soft drop shadow clipped to outside the disc — the fill is translucent,
/// so a plain [BoxShadow] would grey the disc from underneath.
class _OuterShadowPainter extends CustomPainter {
  const _OuterShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Path()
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
          Path()..addRect((Offset.zero & size).inflate(8)),
          circle,
        ),
      )
      ..drawPath(
        circle.shift(const Offset(0, 1)),
        Paint()
          ..color = AppColors.shadowResting
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter oldDelegate) => false;
}

/// An [ActionDisc] in a [AppDimens.toolbarHeight] square tap target.
class ActionDiscButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  const ActionDiscButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final Widget button = Semantics(
      button: true,
      enabled: onPressed != null,
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: AppDimens.toolbarHeight,
          child: Center(child: ActionDisc(child: icon)),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip, child: button);
  }
}
