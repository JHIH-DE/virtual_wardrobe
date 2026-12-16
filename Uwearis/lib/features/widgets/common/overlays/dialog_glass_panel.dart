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
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: AppGlass.panelBlur,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            gradient: AppGlass.panelFill,
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppGlass.sheen),
            child: child,
          ),
        ),
      ),
    );
  }
}
