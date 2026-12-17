import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_glass.dart';

/// The translucent frosted-glass surface behind [AppDialog],
/// [showFeedbackOverlay] and [LoadingOverlay]'s action.
class DialogGlassPanel extends StatelessWidget {
  const DialogGlassPanel({
    super.key,
    required this.borderRadius,
    required this.child,
  });

  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: AppGlass.panelBlur,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: highContrast
                ? AppGlass.panelFillHighContrast
                : AppGlass.panelFill,
            border: Border.all(
              color: highContrast
                  ? AppColors.glassRimHighContrast
                  : AppColors.borderSubtle,
            ),
          ),
          child: DecoratedBox(
            decoration: highContrast
                ? const BoxDecoration()
                : BoxDecoration(gradient: AppGlass.sheen),
            child: child,
          ),
        ),
      ),
    );
  }
}
