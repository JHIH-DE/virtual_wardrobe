import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';

/// Rounded pill: filled [selectedColor] when [selected], outlined otherwise.
/// A [swatch] adds a colour dot before the label.
/// The tap target is padded to [AppDimens.minTouchTarget] tall, so a
/// horizontal strip hosting it needs that much height.
class SelectableChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color selectedColor;
  final Color unselectedFillColor;
  final Color unselectedBorderColor;
  final Color selectedTextColor;
  final Color unselectedTextColor;
  final TextStyle textStyle;
  final EdgeInsetsGeometry padding;
  final Color? swatch;

  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
    this.selectedColor = AppColors.primary,
    this.unselectedFillColor = Colors.transparent,
    this.unselectedBorderColor = AppColors.borderSubtle,
    this.selectedTextColor = AppColors.textOnPrimary,
    this.unselectedTextColor = AppColors.textPrimary,
    this.textStyle = AppTextStyle.semibold14,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    this.swatch,
  });

  static const double _swatchSize = 14;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      textAlign: TextAlign.center,
      style: textStyle.copyWith(
        color: selected ? selectedTextColor : unselectedTextColor,
      ),
    );
    final swatch = this.swatch;
    final pill = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: selected ? selectedColor : unselectedFillColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? selectedColor : unselectedBorderColor,
        ),
      ),
      child: swatch == null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: _swatchSize,
                  height: _swatchSize,
                  decoration: BoxDecoration(
                    color: swatch,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? selectedTextColor
                          : unselectedBorderColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: text),
              ],
            ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppDimens.minTouchTarget),
        child: Center(widthFactor: 1, child: pill),
      ),
    );
  }
}
