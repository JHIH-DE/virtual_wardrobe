import 'package:flutter/cupertino.dart';

import '../../../app/theme/app_colors.dart';
import '../../../data/background_option.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/app_divider.dart';
import '../common/cards/app_card_shell.dart';
import 'outfit_background_field.dart';

/// Create Outfit's render settings: the "Generate AI try-on image" switch
/// and, while it's on, the background row.
class TryOnSettingsCard extends StatelessWidget {
  final bool generateTryOn;

  /// `null` disables the switch (e.g. while a render is in flight).
  final ValueChanged<bool>? onGenerateTryOnChanged;

  final BackgroundOption? selectedBackground;
  final bool backgroundLoading;
  final VoidCallback? onBackgroundTap;

  const TryOnSettingsCard({
    super.key,
    required this.generateTryOn,
    required this.onGenerateTryOnChanged,
    required this.selectedBackground,
    required this.onBackgroundTap,
    this.backgroundLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCardShell(
      padding: EdgeInsets.fromLTRB(16, 16, 16, generateTryOn ? 4 : 16),
      title: l10n.generateTryOnImageTitle,
      subtitle: l10n.generateTryOnImageSubtitle,
      trailing: MergeSemantics(
        child: Semantics(
          label: l10n.generateTryOnImageTitle,
          child: CupertinoSwitch(
            value: generateTryOn,
            activeTrackColor: AppColors.accent,
            onChanged: onGenerateTryOnChanged,
          ),
        ),
      ),
      child: generateTryOn
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppDivider(topSpacing: 4, bottomSpacing: 0),
                OutfitBackgroundField(
                  selected: selectedBackground,
                  isLoading: backgroundLoading,
                  onTap: onBackgroundTap,
                ),
              ],
            )
          : null,
    );
  }
}
