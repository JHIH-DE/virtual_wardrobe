import 'package:flutter/material.dart';

/// Warm cream base, monochrome ink for actions/selection, black icons.
/// UI code uses these instead of raw `Color(0x...)` literals.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color pageBackground = Color(0xFFEFECEB); // warm cream wash
  static const Color surface = Color(0xFFFFFFFF); // cards, toolbars, sheets
  // Backdrop behind a product photo shot on white (Explore's cards).
  static const Color productPhotoBackdrop = Color(0xFFDAD6D0);
  static const Color placeholderSurface = Color(
    0xFFEDEAE3,
  ); // empty photo/avatar wells
  static const Color toolbarBackground = Color(0xFFEFECEB);
  static const Color interactiveArea = Color(0xFFF8F7F4);
  // Pressed-state fill (e.g. DialogOptionCard). #C6C0AB @ 36%.
  static const Color pressedOverlay = Color(0x5CC6C0AB);

  // Text & icons
  static const Color textPrimary = Color(0xFF262420);
  static const Color textSecondary = Color(0xFF6E6A62);
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  // Placeholders and disabled states only: below 3:1 on cream, so never for
  // text or icons that must be read.
  static const Color hintText = Color(0xFF9C978C);
  static const Color icon = textPrimary;
  // Secondary icons (chevrons, a badge's resting icon): 3:1 on cream.
  static const Color iconSubtle = Color(0xFF857F76);
  static const Color navBarInactive = iconSubtle;

  // Borders & dividers
  static const Color borderStrong = Color(0xFFB7AFA0);
  static const Color borderSubtle = Color(0xFFE7E3DA);
  static const Color dividerSubtle = Color(0xFFF1F1F1);

  // Brand — near-black for actions/selection
  static const Color primary = Color(0xFF1A1A1A);

  // Stands out from the monochrome palette (nav center button, primary
  // dialog actions).
  static const Color accent = Color(0xFF6455C8);

  // For things that can't be tapped (values, charts, badges,
  // spinners); `accent` stays the tappable/selected colour.
  static const Color emphasis = Color(0xFFC63500); // 4.5:1 on cream
  static const Color emphasisTint = Color(0x1FC63500); // emphasis @12%

  // E.g. a selected filter chip's background.
  static const Color accentTint = Color(0x1F6455C8); // accent @12%

  // Attention outline (a highlighted AppListCard).
  static const Color accentOutline = Color(0x8C6455C8); // accent @55%

  // State
  // 4.5:1 on cream, and for white text on it.
  static const Color error = Color(0xFFCB261C);
  static const Color success = Color(0xFF3D9140); // e.g. a completed step

  // Trip status dots (TripsPage's section headers)
  static const Color statusOngoing = Color(0xFF4CAF50);
  static const Color statusUpcoming = Color(0xFF4F7FFF);
  static const Color statusPast = Color(0xFF9E9E9E);

  // Disc behind Home's weather illustration, so its pale clouds don't
  // sink into the cream page background: a daytime sky and a night sky.
  static const Color weatherBadgeDay = Color(0xFFDCE5EA);
  static const Color weatherBadgeNight = Color(0xFF4A5878);

  // Header metadata pills: Home's temperature/location, and the outfit tag
  // line on Outfit Details / Today's Outfit (CategoryTagVariant.header).
  static const Color headerChipBackground = Color(0xFFE4E0DD);
  static const Color headerChipText = Color(0xFF514D49);
  static const Color headerChipIcon = Color(0xFF817A73);

  // SegmentedSwitch's track.
  static const Color segmentedTrack = Color(0xFFE6E3E0);

  // CategoryTag (season/style/collection chips)
  static const Color tagBackground = Color(0xFFEFEAE2);
  static const Color tagText = Color(0xFF6F655A);

  // Style Profile pie chart: a validated 5-hue order (adjacent CVD ΔE >= 8).
  // Don't reorder or add a 6th — fold extra series into chartOther. Some
  // are below 3:1 on `surface`, so slices always need a text label.
  static const List<Color> chartCategorical = [
    Color(0xFF2A78D6), // blue
    Color(0xFFA0569A), // plum: orange would read as `emphasis` on the same page
    Color(0xFF1BAF7A), // aqua
    Color(0xFFEDA100), // yellow
    Color(0xFFE87BA4), // magenta
  ];
  // Neutral: the folded bucket isn't a single identity.
  static const Color chartOther = borderStrong;

  // Shared shadow/backdrop tiers
  static const Color shadowResting = Color(
    0x0F000000,
  ); // resting card shadow, black @6%
  static const Color shadowFaint = Color(0x08000000); // black @3%
  static const Color overlaySubtle = Color(
    0x1F000000,
  ); // light overlay/shadow, black @12%
  static const Color surfaceTranslucent = Color(
    0xB3FFFFFF,
  ); // white @70%, e.g. a badge sitting on top of a photo
  static const Color scrimBackdrop = Color(
    0xA6000000,
  ); // full-screen dark backdrop, black @65%
  static const Color shadowSoft = Color(
    0x26000000,
  ); // soft drop shadow (e.g. a card corner badge), black @15%
  static const Color overlayMedium = Color(
    0x8A000000,
  ); // medium-strength overlay (e.g. an avatar's "edit photo" label bar), black @54%
  static const Color scrimMedium = Color(
    0x66000000,
  ); // medium-strength full-screen scrim (e.g. camera header bar), black @40%
  static const Color scrimStrong = Color(
    0x99000000,
  ); // strong full-screen scrim (e.g. camera cutout mask), black @60%
  static const Color mastheadSky = Color(
    0xFFF4EEED,
  ); // Explore masthead's light scrim behind its text
  static const Color onPhotoMuted = Color(
    0x80FFFFFF,
  ); // white @50%, e.g. an inactive carousel dot on a photo
  static const Color surfaceTranslucentMedium = Color(
    0xA6FFFFFF,
  ); // white @65%, e.g. a badge sitting on top of a photo (slightly lighter than surfaceTranslucent)
  // PillButton: frosted white pill (blurred behind).
  static const Color pillFill = Color(0x99FFFFFF); // white @60%
  static const Color scrimFrost = Color(
    0x99FFFFFF,
  ); // white @60%, a frosted LoadingOverlay's wash over a photo
  static const Color scrimFrostHighContrast = Color(
    0xF2FFFFFF,
  ); // white @95%, the same wash under Increase Contrast
  static const Color borderOnDark = Color(
    0x8AFFFFFF,
  ); // subtle border on dark buttons/dialogs, white @54%
  static const Color trueBlack = Color(
    0xFF000000,
  ); // pure opaque black — Material shadowColor, camera viewfinder backdrop/mask base

  // Glass — composed into fills/blurs by AppGlass.
  // Bar (nav bars): warm-grey tint so it stays distinct from white cards.
  static const Color glassBarTop = Color(0xBFF7F5F2); // warm white @75%
  static const Color glassBarBottom = Color(0xA6E9E5DF); // warm grey @65%
  // Field (the assistant's message bar): whiter than the bar, and even.
  static const Color glassField = Color(0xB8FFFFFF); // white @72%
  static const Color glassFieldHighContrast = Color(0xFAFFFFFF); // @98%
  // Panel (dialogs): neutral white so the dimmed barrier doesn't turn it beige.
  static const Color glassPanelTop = Color(0xBFFFFFFF); // white @75%
  static const Color glassPanelBottom = Color(0xA6FFFFFF); // white @65%
  // Shared by bar and panel.
  static const Color glassSheen = Color(0x73FFFFFF); // white @45%
  static const Color glassEdgeHighlight = Color(0xE6FFFFFF); // white @90%
  static const Color glassEdgeShade = Color(0x14000000); // black @8%
  // Icon disc (CircleIconButton): lighter centre, darker edge so it reads on
  // both cream and white (a lighten-only fill vanishes on white).
  static const Color glassIconDiscCenter = Color(0x99FFFFFF); // white @60%
  static const Color glassIconDiscEdge = Color(0x143C3C43); // grey @8%
  static const Color glassIconDiscRim = Color(0x383C3C43); // grey @22%
  static const Color glassIconDiscSheen = Color(0xB3FFFFFF); // white @70%
  // Increase Contrast (MediaQuery.highContrastOf): glass turns near-opaque,
  // drops its sheen, and its rim passes 3:1.
  static const Color glassBarTopHighContrast = Color(0xF7F7F5F2); // @97%
  static const Color glassBarBottomHighContrast = Color(0xF2E9E5DF); // @95%
  static const Color glassPanelTopHighContrast = Color(0xFAFFFFFF); // @98%
  static const Color glassPanelBottomHighContrast = Color(0xF5FFFFFF); // @96%
  static const Color glassDiscHighContrast = Color(0xF2FFFFFF); // white @95%
  static const Color glassRimHighContrast = iconSubtle;
  // Action disc (toolbar), modelled on iOS 26's glass bar buttons.
  static const Color glassActionDiscCenter = Color(0x80FFFFFF); // white @50%
  static const Color glassActionDiscEdge = Color(0x10FFFFFF); // white @6%
  static const Color glassActionDiscRim = Color(
    0x4A3C3C43,
  ); // iOS separator grey @29%
}
