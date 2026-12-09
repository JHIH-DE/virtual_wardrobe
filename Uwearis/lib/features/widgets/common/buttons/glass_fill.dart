import 'package:flutter/material.dart';

/// Glass-style fill behind a filled button: solid [color] (kept opaque so the
/// brand colour reads exactly) with a lighter tint of it along the top and
/// bottom edges.
///
/// [glossy] false paints nothing but keeps the same tree, so a button that
/// toggles between enabled and disabled keeps its state and animates.
class GlassFill extends StatelessWidget {
  final Color color;
  final BorderRadius borderRadius;
  final bool glossy;
  final Widget child;

  const GlassFill({
    super.key,
    required this.color,
    required this.borderRadius,
    this.glossy = true,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!glossy) {
      return DecoratedBox(
        decoration: const BoxDecoration(),
        child: DecoratedBox(
          decoration: const BoxDecoration(),
          child: CustomPaint(child: child),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: borderRadius),
        child: CustomPaint(
          foregroundPainter: _GlassRimPainter(
            tint: color,
            borderRadius: borderRadius,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _GlassRimPainter extends CustomPainter {
  final Color tint;
  final BorderRadius borderRadius;

  const _GlassRimPainter({required this.tint, required this.borderRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final light = Color.lerp(tint, Colors.white, 0.45)!;
    canvas.drawRRect(
      borderRadius.toRRect(rect.deflate(0.75)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            light,
            light.withValues(alpha: 0),
            light.withValues(alpha: 0),
            light,
          ],
          stops: const [0, 0.35, 0.65, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassRimPainter oldDelegate) =>
      oldDelegate.tint != tint || oldDelegate.borderRadius != borderRadius;
}
