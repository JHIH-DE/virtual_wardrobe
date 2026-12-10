import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../buttons/action_disc_button.dart';
import 'selectable_chip.dart';

enum ChipTabRowVariant {
  /// A page's main tabs (the closet's categories).
  page,

  /// Tabs inside a bottom sheet (the background picker): smaller pills.
  sheet,
}

/// A horizontally scrolling row of pill tabs, one selected — the closet's
/// category tabs (`CategorySelector`) and the background picker's.
class ChipTabRow<T> extends StatelessWidget {
  final List<T> tabs;
  final T selected;
  final String Function(T tab) labelOf;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;
  final ChipTabRowVariant variant;

  const ChipTabRow({
    super.key,
    required this.tabs,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.padding = EdgeInsets.zero,
    this.variant = ChipTabRowVariant.page,
  });

  @override
  Widget build(BuildContext context) {
    final inSheet = variant == ChipTabRowVariant.sheet;
    return ListView.separated(
      padding: padding,
      scrollDirection: Axis.horizontal,
      itemCount: tabs.length,
      separatorBuilder: (_, _) => SizedBox(width: inSheet ? 8 : 12),
      itemBuilder: (context, i) {
        final tab = tabs[i];
        return SelectableChip(
          label: labelOf(tab),
          selected: tab == selected,
          onTap: () => onSelected(tab),
          selectedColor: AppColors.primary,
          unselectedFillColor: AppColors.surface,
          unselectedBorderColor: AppColors.borderSubtle,
          unselectedTextColor: AppColors.textPrimary,
          textStyle: inSheet ? AppTextStyle.semibold14 : AppTextStyle.bold16,
          padding: EdgeInsets.symmetric(
            horizontal: inSheet ? 16 : 24,
            vertical: 4,
          ),
          // Matches the toolbar's action discs.
          pillMinHeight: ActionDisc.size,
        );
      },
    );
  }
}
