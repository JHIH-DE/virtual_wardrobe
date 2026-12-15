import 'package:flutter/widgets.dart';

import '../data/bag_details.dart';
import '../data/closet_analysis.dart';
import '../data/garment.dart';
import '../data/top_details.dart';
import 'generated/app_localizations.dart';

extension VersatilityLabelLocalization on VersatilityLabel {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case VersatilityLabel.veryLimited:
        return l10n.versatilityBandVeryLimited;
      case VersatilityLabel.limited:
        return l10n.versatilityBandLimited;
      case VersatilityLabel.moderate:
        return l10n.versatilityBandModerate;
      case VersatilityLabel.versatile:
        return l10n.versatilityBandVersatile;
      case VersatilityLabel.highlyVersatile:
        return l10n.versatilityBandHighlyVersatile;
    }
  }
}

extension GarmentCategoryLocalization on GarmentCategory {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentCategory.top:
        return l10n.categoryTop;
      case GarmentCategory.bottom:
        return l10n.categoryBottom;
      case GarmentCategory.outer:
        return l10n.categoryOuter;
      case GarmentCategory.onePiece:
        return l10n.categoryOnePiece;
      case GarmentCategory.socks:
        return l10n.categorySocks;
      case GarmentCategory.shoes:
        return l10n.categoryShoes;
      case GarmentCategory.accessory:
        return l10n.categoryAccessory;
    }
  }
}

extension GarmentColorLocalization on GarmentColor {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentColor.black:
        return l10n.colorBlack;
      case GarmentColor.white:
        return l10n.colorWhite;
      case GarmentColor.charcoal:
        return l10n.colorCharcoal;
      case GarmentColor.grey:
        return l10n.colorGrey;
      case GarmentColor.beige:
        return l10n.colorBeige;
      case GarmentColor.cream:
        return l10n.colorCream;
      case GarmentColor.brown:
        return l10n.colorBrown;
      case GarmentColor.navy:
        return l10n.colorNavy;
      case GarmentColor.blue:
        return l10n.colorBlue;
      case GarmentColor.green:
        return l10n.colorGreen;
      case GarmentColor.olive:
        return l10n.colorOlive;
      case GarmentColor.khaki:
        return l10n.colorKhaki;
      case GarmentColor.red:
        return l10n.colorRed;
      case GarmentColor.burgundy:
        return l10n.colorBurgundy;
      case GarmentColor.yellow:
        return l10n.colorYellow;
      case GarmentColor.orange:
        return l10n.colorOrange;
      case GarmentColor.pink:
        return l10n.colorPink;
      case GarmentColor.purple:
        return l10n.colorPurple;
      case GarmentColor.multicolor:
        return l10n.colorMulticolor;
    }
  }
}

extension GarmentFitLocalization on GarmentFit {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentFit.skinny:
        return l10n.fitSkinny;
      case GarmentFit.slim:
        return l10n.fitSlim;
      case GarmentFit.regular:
        return l10n.fitRegular;
      case GarmentFit.relaxed:
        return l10n.fitRelaxed;
      case GarmentFit.oversized:
        return l10n.fitOversized;
    }
  }
}

extension GarmentSilhouetteLocalization on GarmentSilhouette {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentSilhouette.straight:
        return l10n.silhouetteStraight;
      case GarmentSilhouette.boxy:
        return l10n.silhouetteBoxy;
      case GarmentSilhouette.longline:
        return l10n.silhouetteLongline;
      case GarmentSilhouette.cropped:
        return l10n.silhouetteCropped;
      case GarmentSilhouette.cocoon:
        return l10n.silhouetteCocoon;
      case GarmentSilhouette.tapered:
        return l10n.silhouetteTapered;
      case GarmentSilhouette.balloon:
        return l10n.silhouetteBalloon;
      case GarmentSilhouette.jogger:
        return l10n.silhouetteJogger;
      case GarmentSilhouette.flared:
        return l10n.silhouetteFlared;
      case GarmentSilhouette.pencil:
        return l10n.silhouettePencil;
      case GarmentSilhouette.aLine:
        return l10n.silhouetteALine;
      case GarmentSilhouette.pleated:
        return l10n.silhouettePleated;
      case GarmentSilhouette.shift:
        return l10n.silhouetteShift;
      case GarmentSilhouette.fitAndFlare:
        return l10n.silhouetteFitAndFlare;
    }
  }
}

extension GarmentSleeveLengthLocalization on GarmentSleeveLength {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentSleeveLength.sleeveless:
        return l10n.sleeveSleeveless;
      case GarmentSleeveLength.short:
        return l10n.sleeveShort;
      case GarmentSleeveLength.threeQuarter:
        return l10n.sleeveThreeQuarter;
      case GarmentSleeveLength.long:
        return l10n.sleeveLong;
    }
  }
}

extension GarmentClosureLocalization on GarmentClosure {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      GarmentClosure.zipper => l10n.closureZipper,
      GarmentClosure.button => l10n.closureButton,
      GarmentClosure.none => l10n.closureNone,
    };
  }
}

extension GarmentCropLengthLocalization on GarmentCropLength {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    switch (this) {
      case GarmentCropLength.fullLength:
        return l10n.cropFullLength;
      case GarmentCropLength.nineLength:
        return l10n.cropNineLength;
      case GarmentCropLength.sevenLength:
        return l10n.cropSevenLength;
      case GarmentCropLength.fiveLength:
        return l10n.cropFiveLength;
      case GarmentCropLength.shorts:
        return l10n.cropShorts;
    }
  }
}

extension BagTypeLocalization on BagType {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      BagType.sacoche => l10n.bagTypeSacoche,
      BagType.tote => l10n.bagTypeTote,
      BagType.backpack => l10n.bagTypeBackpack,
      BagType.messenger => l10n.bagTypeMessenger,
      BagType.shoulderBag => l10n.bagTypeShoulderBag,
      BagType.crossbodyBag => l10n.bagTypeCrossbodyBag,
      BagType.handbag => l10n.bagTypeHandbag,
      BagType.clutch => l10n.bagTypeClutch,
      BagType.waistBag => l10n.bagTypeWaistBag,
      BagType.bucketBag => l10n.bagTypeBucketBag,
      BagType.other => l10n.bagTypeOther,
    };
  }
}

extension StrapWidthClassLocalization on StrapWidthClass {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      StrapWidthClass.extraThin => l10n.strapWidthExtraThin,
      StrapWidthClass.thin => l10n.strapWidthThin,
      StrapWidthClass.medium => l10n.strapWidthMedium,
      StrapWidthClass.wide => l10n.strapWidthWide,
      StrapWidthClass.unknown => l10n.strapWidthUnknown,
    };
  }
}

extension TopNecklineLocalization on TopNeckline {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      TopNeckline.crew => l10n.necklineCrew,
      TopNeckline.vNeck => l10n.necklineVNeck,
      TopNeckline.scoop => l10n.necklineScoop,
      TopNeckline.boat => l10n.necklineBoat,
      TopNeckline.square => l10n.necklineSquare,
      TopNeckline.henley => l10n.necklineHenley,
      TopNeckline.polo => l10n.necklinePolo,
      TopNeckline.shirtCollar => l10n.necklineShirtCollar,
      TopNeckline.mockNeck => l10n.necklineMockNeck,
      TopNeckline.turtleneck => l10n.necklineTurtleneck,
      TopNeckline.hooded => l10n.necklineHooded,
      TopNeckline.other => l10n.necklineOther,
    };
  }
}

extension NecklineWidthLocalization on NecklineWidth {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      NecklineWidth.narrow => l10n.necklineWidthNarrow,
      NecklineWidth.regular => l10n.necklineWidthRegular,
      NecklineWidth.wide => l10n.necklineWidthWide,
    };
  }
}

extension NecklineRibLocalization on NecklineRib {
  String localizedLabel(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      NecklineRib.none => l10n.necklineRibNone,
      NecklineRib.thin => l10n.necklineRibThin,
      NecklineRib.regular => l10n.necklineRibRegular,
      NecklineRib.thick => l10n.necklineRibThick,
    };
  }
}
