import 'dart:ui';

import 'package:flutter/painting.dart';

import 'app_colors.dart';

/// Glass materials built from [AppColors]' `glass*` colors.
///
/// - bar: bottom nav bars and the wardrobe quick-action menu ([NavBarGlass]).
/// - field: the assistant's message bar ([NavBarGlass], `field`).
/// - panel: dialogs and overlays ([DialogGlassPanel]).
/// - icon disc: [CircleIconButton].
/// - action disc: toolbar [ActionDiscButton].
/// - pill: [PillButton].
///
/// Under Increase Contrast (`MediaQuery.highContrastOf`) each material uses
/// its `HighContrast` fill, no sheen, and [AppColors.glassRimHighContrast].
abstract class AppGlass {
  static const LinearGradient barFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.glassBarTop, AppColors.glassBarBottom],
  );
  static const LinearGradient barFillHighContrast = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      AppColors.glassBarTopHighContrast,
      AppColors.glassBarBottomHighContrast,
    ],
  );
  static final ImageFilter barBlur = ImageFilter.blur(sigmaX: 20, sigmaY: 20);

  static const LinearGradient panelFill = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.glassPanelTop, AppColors.glassPanelBottom],
  );
  static const LinearGradient panelFillHighContrast = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      AppColors.glassPanelTopHighContrast,
      AppColors.glassPanelBottomHighContrast,
    ],
  );
  static final ImageFilter panelBlur = ImageFilter.blur(sigmaX: 16, sigmaY: 16);

  // White highlight over the top half of a bar or panel.
  static final LinearGradient sheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [AppColors.glassSheen, AppColors.glassSheen.withValues(alpha: 0)],
    stops: const [0, 0.5],
  );

  // Fades to clear *white*: Colors.transparent is clear black and would grey
  // the blend.
  static final RadialGradient iconDiscFill = RadialGradient(
    colors: [
      AppColors.glassIconDiscCenter,
      AppColors.glassIconDiscCenter.withValues(alpha: 0),
      AppColors.glassIconDiscEdge,
    ],
    stops: const [0, 0.7, 1],
  );
  static final LinearGradient iconDiscSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      AppColors.glassIconDiscSheen,
      AppColors.glassIconDiscSheen.withValues(alpha: 0),
    ],
    stops: const [0, 0.45],
  );

  static const RadialGradient actionDiscFill = RadialGradient(
    colors: [AppColors.glassActionDiscCenter, AppColors.glassActionDiscEdge],
  );

  static final ImageFilter pillBlur = ImageFilter.blur(sigmaX: 10, sigmaY: 10);
}
