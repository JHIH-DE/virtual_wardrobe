import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_durations.dart';

/// The round check in a selectable tile's corner: accent with a white check
/// when [selected], plain white otherwise.
class SelectionCheckDot extends StatelessWidget {
  final bool selected;

  static const double size = 24;

  const SelectionCheckDot({super.key, required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: AppDurations.fast,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? AppColors.accent : AppColors.surface,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadowResting,
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: selected
          ? const Icon(Icons.check, color: AppColors.textOnPrimary, size: 14)
          : null,
    );
  }
}
