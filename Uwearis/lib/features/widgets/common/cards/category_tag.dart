import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';

enum CategoryTagVariant {
  standard,

  /// Metadata under a page title: Home's weather and location, Outfit
  /// Details / Today's Outfit's tag line.
  header,
}

class CategoryTag extends StatelessWidget {
  static const TextStyle labelStyle = AppTextStyle.bold12;
  static const double horizontalPadding = 10;

  final String label;
  final Color? borderColor;
  final CategoryTagVariant variant;

  /// Optional glyph before [label] (the outfit header's temperature).
  final IconData? icon;

  /// Wraps a label too wide for one line instead of ellipsizing it, for a
  /// tag whose whole text matters (Create Outfit's adjustment tags).
  final bool wrapsLabel;

  const CategoryTag({
    super.key,
    required this.label,
    this.borderColor,
    this.variant = CategoryTagVariant.standard,
    this.icon,
    this.wrapsLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final isHeader = variant == CategoryTagVariant.header;
    final text = Text(
      label,
      style: labelStyle.copyWith(
        color: isHeader ? AppColors.headerChipText : AppColors.tagText,
      ),
      maxLines: wrapsLabel ? null : 1,
      overflow: wrapsLabel ? null : TextOverflow.ellipsis,
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 4,
      ),
      decoration: ShapeDecoration(
        color: isHeader
            ? AppColors.headerChipBackground
            : AppColors.tagBackground,
        shape: StadiumBorder(
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!),
        ),
      ),
      child: icon == null ? text : _withIcon(text, isHeader),
    );
  }

  Widget _withIcon(Widget text, bool isHeader) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: isHeader ? AppColors.headerChipIcon : AppColors.tagText,
        ),
        const SizedBox(width: 4),
        Flexible(child: text),
      ],
    );
  }
}
