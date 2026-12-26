import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/providers/agent_status_provider.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../agent/agent_avatar.dart';
import 'nav_bar_tab.dart';
import 'pressed_state_mixin.dart';

enum WardrobeTab { home, closet, outfits, tripPlanner }

/// Lets a descendant page switch `WardrobeShell`'s tab or show its loading
/// overlay.
class WardrobeShellScope extends InheritedWidget {
  final ValueChanged<WardrobeTab> selectTab;

  /// A shell-level overlay, since a tab body sits below [WardrobeNavBar] and
  /// can't cover it. Shown only while [tab] is active — every tab stays
  /// mounted, so a background tab's fetch must not mask the screen.
  final void Function(bool loading, {String? label, required WardrobeTab tab})
  setLoading;

  const WardrobeShellScope({
    super.key,
    required this.selectTab,
    required this.setLoading,
    required super.child,
  });
  static WardrobeShellScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WardrobeShellScope>();

  @override
  bool updateShouldNotify(WardrobeShellScope oldWidget) =>
      selectTab != oldWidget.selectTab || setLoading != oldWidget.setLoading;
}

/// Floating bottom nav bar with the assistant's entry raised in the center.
/// Presentational only; the host handles [onSelect] / [onOpenAssistant] and
/// passes the assistant's [agentStatus].
class WardrobeNavBar extends StatelessWidget {
  final WardrobeTab current;
  final ValueChanged<WardrobeTab> onSelect;
  final VoidCallback onOpenAssistant;
  final AgentStatus agentStatus;

  const WardrobeNavBar({
    super.key,
    required this.current,
    required this.onSelect,
    required this.onOpenAssistant,
    this.agentStatus = AgentStatus.idle,
  });

  static const double _centerButtonSize = 56;
  static const double _notchRadius = 34;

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
          // The spacer keeps the button inside the Stack's bounds — a
          // negative offset would leave its top half untappable. Its
          // working arc may still reach past them.
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: _centerButtonSize / 2),
                  NavBarGlass(
                    clipper: const _NotchedBarClipper(
                      notchRadius: _notchRadius,
                    ),
                    child: NavBarTabRow(
                      children: [
                        _tab(
                          WardrobeTab.home,
                          icon: NavBarIcon.home,
                          label: l10n.navHome,
                        ),
                        _tab(
                          WardrobeTab.closet,
                          icon: NavBarIcon.closet,
                          label: l10n.navCloset,
                        ),
                        SizedBox(width: _notchGapFor(context)),
                        _tab(
                          WardrobeTab.outfits,
                          icon: NavBarIcon.outfits,
                          label: l10n.navOutfits,
                        ),
                        _tab(
                          WardrobeTab.tripPlanner,
                          icon: NavBarIcon.trips,
                          label: l10n.navTrips,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                child: _AssistantButton(
                  size: _centerButtonSize,
                  status: agentStatus,
                  semanticLabel: _assistantLabel(l10n),
                  onTap: onOpenAssistant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _assistantLabel(AppLocalizations l10n) {
    final state = switch (agentStatus) {
      AgentStatus.idle => null,
      AgentStatus.newSuggestion => l10n.agentStatusNewSuggestion,
      AgentStatus.working => l10n.agentStatusWorking,
      AgentStatus.ready => l10n.agentStatusReady,
    };
    return state == null
        ? l10n.assistantTitle
        : '${l10n.assistantTitle}, $state';
  }

  /// Wide enough that the highlights beside the notch keep
  /// [NavBarTab.highlightInset] from it, as they do from the bar's edges.
  double _notchGapFor(BuildContext context) {
    const inset = NavBarTab.highlightInset;
    final r = NavBarTab.highlightRadiusFor(context);
    final toCenter = math.sqrt(
      math.pow(_notchRadius + inset + r, 2) - math.pow(inset + r, 2),
    );
    return math.max(_centerButtonSize, 2 * (toCenter - r));
  }

  Widget _tab(
    WardrobeTab tab, {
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

class _AssistantButton extends StatefulWidget {
  final double size;
  final AgentStatus status;
  final String semanticLabel;
  final VoidCallback onTap;

  const _AssistantButton({
    required this.size,
    required this.status,
    required this.semanticLabel,
    required this.onTap,
  });

  @override
  State<_AssistantButton> createState() => _AssistantButtonState();
}

class _AssistantButtonState extends State<_AssistantButton>
    with PressedStateMixin<_AssistantButton> {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setPressed(true),
        onTapUp: (_) => setPressed(false),
        onTapCancel: () => setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: pressed ? 0.88 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: AgentAvatar(
            size: widget.size,
            status: widget.status,
            style: AgentAvatarStyle.floating,
          ),
        ),
      ),
    );
  }
}

/// Rounded rect with a top-center notch for the raised button.
/// [CircularNotchedRectangle] avoids the sharp cusps a plain
/// rect-minus-circle would leave.
/// A stadium (fully round ends) with the center button's notch cut out.
class _NotchedBarClipper extends CustomClipper<Path> {
  final double notchRadius;

  const _NotchedBarClipper({required this.notchRadius});

  @override
  Path getClip(Size size) {
    final host = Rect.fromLTWH(0, 0, size.width, size.height);
    final guest = Rect.fromCircle(
      center: Offset(size.width / 2, 0),
      radius: notchRadius,
    );
    final smoothNotchedPath = const CircularNotchedRectangle().getOuterPath(
      host,
      guest,
    );
    final roundedCornersPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(host, Radius.circular(size.height / 2)),
      );
    return Path.combine(
      PathOperation.intersect,
      smoothNotchedPath,
      roundedCornersPath,
    );
  }

  @override
  bool shouldReclip(covariant _NotchedBarClipper oldClipper) =>
      oldClipper.notchRadius != notchRadius;
}
