import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';

/// A colour dot: [color], or [gradient] for a colour no single [Color]
/// shows (multicolor). [child] sits centred on it (a picker's check).
class SwatchDot extends StatelessWidget {
  final Color? color;
  final Gradient? gradient;
  final double size;
  final Color borderColor;
  final double borderWidth;
  final Widget? child;

  const SwatchDot({
    super.key,
    this.color,
    this.gradient,
    required this.size,
    this.borderColor = AppColors.borderSubtle,
    this.borderWidth = 1,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: gradient == null ? color : null,
        gradient: gradient,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: child,
    );
  }
}
