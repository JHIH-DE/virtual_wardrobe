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

  static const double _dividerSpace = 17;

  @override
  Widget build(BuildContext context) {
    if (actions.length == 1) {
      return Center(child: TextActionButton(actions.first));
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final share =
            (constraints.maxWidth - _dividerSpace * (actions.length - 1)) /
            actions.length;
        final fits = actions.every(
          (a) =>
              longestLatinWordWidth(a.label, AppTextStyle.medium14, scaler) +
                  TextActionButton._iconSize +
                  TextActionButton._iconGap +
                  TextActionButton.labelPadding * 2 <=
              share,
        );
        if (!fits) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final a in actions) Center(child: TextActionButton(a)),
            ],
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
              Expanded(child: Center(child: TextActionButton(actions[i]))),
            ],
          ],
        );
      },
    );
  }
}

/// One text-only action (accent icon + label, no fill), sized to its label;
/// [TextActionBar] lays several out in a row.
class TextActionButton extends StatelessWidget {
  final TextAction action;

  const TextActionButton(this.action, {super.key});

  static const double _iconSize = 20;
  static const double _iconGap = 8;

  /// Horizontal padding between the button's edge and its icon / label.
  static const double labelPadding = 12;

  /// The button's width with its label on one line.
  static double widthFor(TextAction action, TextScaler scaler) {
    final label = TextPainter(
      text: TextSpan(text: action.label, style: AppTextStyle.medium14),
      textScaler: scaler,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return labelPadding * 2 + _iconSize + _iconGap + label.width;
  }

  @override
  Widget build(BuildContext context) {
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
        padding: const EdgeInsets.symmetric(horizontal: labelPadding),
        foregroundColor: AppColors.accent,
      ),
    );
  }
}
