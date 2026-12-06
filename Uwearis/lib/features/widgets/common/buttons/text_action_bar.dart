import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../adaptive_side_layout.dart';

/// One action in a [TextActionBar]; a null [onPressed] shows it disabled.
class TextAction {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const TextAction({required this.icon, required this.label, this.onPressed});
}

/// Text-only actions (accent icon + label, no fill) sharing a row equally,
/// each centred in its share with a thin divider centred between them. Once
/// a label's longest word no longer fits its share (enlarged text), they
/// stack instead.
class TextActionBar extends StatelessWidget {
  final List<TextAction> actions;

  const TextActionBar({super.key, required this.actions});

  static const double _iconSize = 20;
  static const double _iconGap = 8;
  static const double _padding = 12;
  static const double _dividerSpace = 17;

  @override
  Widget build(BuildContext context) {
    if (actions.length == 1) return Center(child: _buildAction(actions.first));
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final share =
            (constraints.maxWidth - _dividerSpace * (actions.length - 1)) /
            actions.length;
        final fits = actions.every(
          (a) =>
              longestLatinWordWidth(a.label, AppTextStyle.medium14, scaler) +
                  _iconSize +
                  _iconGap +
                  _padding * 2 <=
              share,
        );
        if (!fits) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [for (final a in actions) Center(child: _buildAction(a))],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0)
                Container(
                  width: 1,
                  height: 20,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  color: AppColors.borderSubtle,
                ),
              Expanded(child: Center(child: _buildAction(actions[i]))),
            ],
          ],
        );
      },
    );
  }

  Widget _buildAction(TextAction action) {
    final color = action.onPressed == null
        ? AppColors.hintText
        : AppColors.accent;
    return TextButton.icon(
      onPressed: action.onPressed,
      icon: Icon(action.icon, size: _iconSize, color: color),
      label: Text(
        action.label,
        textAlign: TextAlign.center,
        style: AppTextStyle.medium14.copyWith(color: color),
      ),
      style: TextButton.styleFrom(
        minimumSize: const Size(0, AppDimens.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: _padding),
        foregroundColor: AppColors.accent,
      ),
    );
  }
}
