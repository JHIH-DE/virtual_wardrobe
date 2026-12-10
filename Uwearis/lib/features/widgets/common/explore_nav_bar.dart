import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';
import 'nav_bar_tab.dart';

enum ExploreTab { home, search, bag, saved, inbox }

/// `ExploreShell`'s bottom nav: [WardrobeNavBar]'s frosted pill and tab sizing
/// with five tabs and no raised center button. Purely presentational.
class ExploreNavBar extends StatelessWidget {
  final ExploreTab current;
  final ValueChanged<ExploreTab> onSelect;

  const ExploreNavBar({
    super.key,
    required this.current,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: NavBarGlass(
            clipper: const ShapeBorderClipper(shape: StadiumBorder()),
            child: NavBarTabRow(
              children: [
                _tab(
                  ExploreTab.home,
                  icon: NavBarIcon.home,
                  label: l10n.navHome,
                ),
                _tab(
                  ExploreTab.search,
                  icon: NavBarIcon.search,
                  label: l10n.exploreNavSearch,
                ),
                _tab(
                  ExploreTab.bag,
                  icon: NavBarIcon.bag,
                  label: l10n.exploreNavBag,
                ),
                _tab(
                  ExploreTab.saved,
                  icon: NavBarIcon.saved,
                  label: l10n.exploreNavSaved,
                ),
                _tab(
                  ExploreTab.inbox,
                  icon: NavBarIcon.inbox,
                  label: l10n.exploreNavInbox,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    ExploreTab tab, {
    required NavBarIcon icon,
    required String label,
  }) {
    return NavBarTab(
      icon: icon,
      label: label,
      isActive: tab == current,
      onTap: () => onSelect(tab),
    );
  }
}
