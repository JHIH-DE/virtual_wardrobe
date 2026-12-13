import 'package:flutter/material.dart';

import '../../../app/theme/app_text_styles.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/adaptive_side_layout.dart';
import '../common/buttons/text_action_bar.dart';
import '../common/cards/app_card_shell.dart';
import '../common/section_title.dart';

/// One suggested outfit in Garment Details' Closet Match sheet: [title] and
/// an optional "Try It On" text action (hidden when [onTryOn] is null) over
/// [child]; the action moves under the title once they no longer fit side by
/// side.
class GarmentOutfitIdeasCard extends StatelessWidget {
  static const double _inset = 14;

  final String title;
  final VoidCallback? onTryOn;
  final Widget child;

  const GarmentOutfitIdeasCard({
    super.key,
    required this.title,
    this.onTryOn,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AppCardShell(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              _inset,
              4,
              onTryOn == null ? _inset : _inset - TextActionButton.labelPadding,
              0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: kMinInteractiveDimension,
              ),
              child: onTryOn == null
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SectionTitle(title, style: AppTextStyle.bold18),
                    )
                  : AdaptiveSideLayout(
                      sideEdge: AdaptiveSide.trailing,
                      side: TextActionButton(
                        TextAction(
                          icon: Icons.checkroom_outlined,
                          label: AppLocalizations.of(context).tryItOn,
                          onPressed: onTryOn,
                        ),
                      ),
                      content: SectionTitle(title, style: AppTextStyle.bold18),
                      gap: 8,
                      stackedGap: 0,
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, _inset),
            child: child,
          ),
        ],
      ),
    );
  }
}
