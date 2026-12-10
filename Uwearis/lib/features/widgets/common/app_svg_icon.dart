import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/theme/app_colors.dart';

/// Settings glyphs: Icons8 Forma Regular SVGs in `assets/icons/settings/`
/// (https://icons8.com, paid licence; no attribution needed).
abstract final class SettingsIcons {
  static const _dir = 'assets/icons/settings';
  static const points = '$_dir/points.svg';
  static const personalDetails = '$_dir/personal_details.svg';
  static const outfitProfile = '$_dir/outfit_profile.svg';
  static const language = '$_dir/language.svg';
  static const help = '$_dir/help.svg';
  static const debug = '$_dir/debug.svg';
  static const logout = '$_dir/logout.svg';
  static const deleteAccount = '$_dir/delete_account.svg';
  static const privacyPolicy = '$_dir/privacy_policy.svg';
  static const terms = '$_dir/terms.svg';
  static const contactSupport = '$_dir/contact_support.svg';
  static const aiConsent = '$_dir/ai_consent.svg';
  static const check = '$_dir/check.svg';
  static const arrowRight = '$_dir/arrow_right.svg';
  static const location = '$_dir/location.svg';
  static const error = '$_dir/error.svg';
  static const facePhoto = '$_dir/face_photo.svg';
  static const bodyPhoto = '$_dir/body_photo.svg';
}

/// App-wide glyphs in `assets/icons/common/` (Icons8, paid licence): Forma
/// Regular single-colour ones for [AppSvgIcon], Retro full-colour ones for
/// [SvgPicture] as-is.
abstract final class CommonIcons {
  static const _dir = 'assets/icons/common';
  static const arrowDown = '$_dir/arrow_down.svg';
  static const success = '$_dir/success.svg';
  static const deleteSuccess = '$_dir/delete_success.svg';
}

/// A single-colour SVG glyph laid out and tinted like an [Icon]: [size]
/// square (24 by default), [color] or the ambient [IconTheme] colour. The
/// assets keep Material's ~2/24 inner padding, so they read at the same
/// weight as the icons they sit beside.
class AppSvgIcon extends StatelessWidget {
  final String asset;
  final Color? color;
  final double size;

  const AppSvgIcon(this.asset, {super.key, this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    final tint = color ?? IconTheme.of(context).color ?? AppColors.icon;
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}
