import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import 'section_title.dart';

/// A card's [SectionTitle] with an optional explanatory [subtitle].
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const SectionHeader({super.key, required this.title, this.subtitle});

  // Trimmed line height so a card's top inset matches its sides.
  static final TextStyle titleStyle = AppTextStyle.bold16.copyWith(height: 1);

  /// For a card that lays its header out itself (`CardTitleLine`).
  static Widget subtitleText(String subtitle) => Text(
    subtitle,
    style: AppTextStyle.regular14.copyWith(
      color: AppColors.textSecondary,
      height: 1.3,
    ),
  );

  static const double subtitleGap = 10;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title, style: titleStyle),
        if (subtitle != null) ...[
          const SizedBox(height: subtitleGap),
          subtitleText(subtitle),
        ],
      ],
    );
  }
}
