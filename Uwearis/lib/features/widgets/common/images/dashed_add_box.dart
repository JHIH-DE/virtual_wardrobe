import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import 'dashed_border_painter.dart';

/// A dashed rounded box with a "+" in the middle: the "add" placeholder
/// (Add Garment rows, an empty day in Outfit Calendar). Fills its parent.
class DashedAddBox extends StatelessWidget {
  final bool enabled;
  final double radius;
  final double iconSize;

  const DashedAddBox({
    super.key,
    this.enabled = true,
    this.radius = AppDimens.cardRadius,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: DashedBorderPainter(
        color: enabled ? AppColors.borderStrong : AppColors.hintText,
        radius: radius,
      ),
      child: Center(
        child: Icon(
          Icons.add,
          size: iconSize,
          color: enabled ? AppColors.icon : AppColors.hintText,
        ),
      ),
    );
  }
}
