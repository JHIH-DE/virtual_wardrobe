import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../pages/settings/settings_page.dart';
import 'action_disc_button.dart';

/// The toolbar action that opens Settings.
class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ActionDiscButton(
      tooltip: AppLocalizations.of(context).settings,
      icon: const Icon(
        LucideIcons400.settings,
        size: 24,
        color: AppColors.icon,
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SettingsPage()),
        );
      },
    );
  }
}
