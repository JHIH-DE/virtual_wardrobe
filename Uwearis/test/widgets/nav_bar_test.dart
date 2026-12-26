import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/agent_status_provider.dart';
import 'package:uwearis/features/widgets/agent/agent_avatar.dart';
import 'package:uwearis/features/widgets/common/explore_nav_bar.dart';
import 'package:uwearis/features/widgets/common/nav_bar_tab.dart';
import 'package:uwearis/features/widgets/common/wardrobe_nav_bar.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

/// Each tab's tap/highlight area.
List<double> _tabWidths(WidgetTester tester, int count) {
  final tabs = find.byType(NavBarTab);
  expect(tabs, findsNWidgets(count));
  return [
    for (final e in tabs.evaluate())
      tester
          .getSize(
            find.descendant(
              of: find.byWidget(e.widget),
              matching: find.byType(InkWell),
            ),
          )
          .width,
  ];
}

/// Whether [p] is inside the stadium (round-ended pill) [bar].
bool _inStadium(Rect bar, Offset p, {double slack = 0.5}) {
  if (!bar.inflate(slack).contains(p)) return false;
  final r = bar.height / 2;
  final cy = bar.center.dy;
  if (p.dx < bar.left + r) {
    return (p - Offset(bar.left + r, cy)).distance <= r + slack;
  }
  if (p.dx > bar.right - r) {
    return (p - Offset(bar.right - r, cy)).distance <= r + slack;
  }
  return true;
}

void _expectInsideStadium(
  WidgetTester tester,
  Rect bar,
  Finder part, {
  double slack = 0.5,
}) {
  for (final e in part.evaluate()) {
    final rect = tester.getRect(find.byWidget(e.widget));
    if (rect.isEmpty) continue;
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      expect(
        _inStadium(bar, corner, slack: slack),
        isTrue,
        reason: '$rect pokes out of $bar',
      );
    }
  }
}

/// The tap highlight sits the same distance from the bar's top and bottom.
void _expectHighlightCentered(WidgetTester tester) {
  final bar = tester.getRect(find.byType(NavBarGlass));
  for (final e in find.byType(NavBarTab).evaluate()) {
    final ink = tester.getRect(
      find.descendant(
        of: find.byWidget(e.widget),
        matching: find.byType(InkWell),
      ),
    );
    expect(ink.top - bar.top, greaterThan(0));
    expect(ink.top - bar.top, closeTo(bar.bottom - ink.bottom, 0.5));
  }
  // The outer tabs' highlight keeps the same gap from the bar's round ends.
  Rect ink(Element e) => tester.getRect(
    find.descendant(
      of: find.byWidget(e.widget),
      matching: find.byType(InkWell),
    ),
  );
  final tabs = find.byType(NavBarTab).evaluate().toList();
  final first = ink(tabs.first);
  final last = ink(tabs.last);
  final gap = first.top - bar.top;
  expect(first.left - bar.left, closeTo(gap, 0.5));
  expect(bar.right - last.right, closeTo(gap, 0.5));
}

/// Icons stay clear of the round ends.
void _expectNothingClipped(WidgetTester tester) {
  final bar = tester.getRect(find.byType(NavBarGlass));
  final tabs = find.byType(NavBarTab);
  _expectInsideStadium(
    tester,
    bar,
    find.descendant(of: tabs, matching: find.byType(SvgPicture)),
  );
}

Future<void> _pumpMain(
  WidgetTester tester, {
  WardrobeTab current = WardrobeTab.home,
}) => pumpApp(
  tester,
  Scaffold(
    body: Stack(
      children: [
        WardrobeNavBar(
          current: current,
          onSelect: (_) {},
          onOpenAssistant: () {},
        ),
      ],
    ),
  ),
);

Future<void> _pumpExplore(
  WidgetTester tester, {
  ExploreTab current = ExploreTab.home,
}) => pumpApp(
  tester,
  Scaffold(
    body: Stack(
      children: [ExploreNavBar(current: current, onSelect: (_) {})],
    ),
  ),
);

void main() {
  setUpAll(loadAppFont);

  testWidgets('tabs show icons only, and the label stays for semantics', (
    tester,
  ) async {
    await _pumpMain(tester);
    expect(
      find.descendant(of: find.byType(NavBarTab), matching: find.byType(Text)),
      findsNothing,
    );
    final first = tester.widget<NavBarTab>(find.byType(NavBarTab).first);
    expect(find.bySemanticsLabel(first.label), findsOneWidget);
  });

  Rect inkRect(WidgetTester tester, int tab) => tester.getRect(
    find.descendant(
      of: find.byWidget(
        tester.widgetList<NavBarTab>(find.byType(NavBarTab)).elementAt(tab),
      ),
      matching: find.byType(InkWell),
    ),
  );

  Rect highlightRect(WidgetTester tester) =>
      tester.getRect(find.byKey(NavBarTabRow.highlightKey));

  Future<void> pumpSwitchable(
    WidgetTester tester,
    ValueNotifier<WardrobeTab> current, {
    bool disableAnimations = false,
  }) => pumpApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: disableAnimations),
        child: Scaffold(
          body: ValueListenableBuilder<WardrobeTab>(
            valueListenable: current,
            builder: (_, tab, _) => Stack(
              children: [
                WardrobeNavBar(
                  current: tab,
                  onSelect: (t) => current.value = t,
                  onOpenAssistant: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  testWidgets('one highlight sits exactly behind the selected tab', (
    tester,
  ) async {
    await _pumpMain(tester, current: WardrobeTab.closet);
    await tester.pumpAndSettle();
    expect(find.byKey(NavBarTabRow.highlightKey), findsOneWidget);
    final box = tester.widget<DecoratedBox>(
      find.byKey(NavBarTabRow.highlightKey),
    );
    expect(
      (box.decoration as BoxDecoration).color,
      Theme.of(tester.element(find.byType(NavBarTab).first)).highlightColor,
    );
    expect(highlightRect(tester), inkRect(tester, 1));
  });

  testWidgets('the highlight slides to a newly selected tab', (tester) async {
    final current = ValueNotifier(WardrobeTab.home);
    addTearDown(current.dispose);
    await pumpSwitchable(tester, current);
    await tester.pumpAndSettle();
    final from = inkRect(tester, 0);
    expect(highlightRect(tester), from);

    await tester.tap(find.byType(NavBarTab).at(3));
    await tester.pump();
    await tester.pump();
    await tester.pump(NavBarTabRow.slideDuration ~/ 2);
    final mid = highlightRect(tester);
    final to = inkRect(tester, 3);
    expect(mid.left, greaterThan(from.left));
    expect(mid.left, lessThan(to.left));

    await tester.pumpAndSettle();
    expect(highlightRect(tester), to);
  });

  testWidgets('with Reduce Motion the highlight moves at once', (tester) async {
    final current = ValueNotifier(WardrobeTab.home);
    addTearDown(current.dispose);
    await pumpSwitchable(tester, current, disableAnimations: true);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(NavBarTab).at(3));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    expect(highlightRect(tester), inkRect(tester, 3));
  });

  double iconScale(WidgetTester tester, int tab) => tester
      .widget<ScaleTransition>(
        find.descendant(
          of: find.byType(NavBarTab).at(tab),
          matching: find.byType(ScaleTransition),
        ),
      )
      .scale
      .value;

  testWidgets('a newly selected icon cross-fades and bounces once', (
    tester,
  ) async {
    final current = ValueNotifier(WardrobeTab.home);
    addTearDown(current.dispose);
    await pumpSwitchable(tester, current);
    await tester.pumpAndSettle();
    expect(iconScale(tester, 0), 1.0);
    expect(iconScale(tester, 2), 1.0);

    await tester.tap(find.byType(NavBarTab).at(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(iconScale(tester, 2), greaterThan(1.05));
    expect(iconScale(tester, 0), 1.0);
    // Both glyphs are on screen while they cross-fade.
    expect(
      find.descendant(
        of: find.byType(NavBarTab).at(2),
        matching: find.byType(SvgPicture),
      ),
      findsNWidgets(2),
    );

    await tester.pumpAndSettle();
    expect(iconScale(tester, 2), 1.0);
    expect(
      find.descendant(
        of: find.byType(NavBarTab).at(2),
        matching: find.byType(SvgPicture),
      ),
      findsOneWidget,
    );
  });

  testWidgets('with Reduce Motion the icon neither bounces nor fades', (
    tester,
  ) async {
    final current = ValueNotifier(WardrobeTab.home);
    addTearDown(current.dispose);
    await pumpSwitchable(tester, current, disableAnimations: true);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(NavBarTab).at(2));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(iconScale(tester, 2), 1.0);
    expect(
      find.descendant(
        of: find.byType(NavBarTab).at(2),
        matching: find.byType(SvgPicture),
      ),
      findsOneWidget,
    );
  });

  for (final locale in [const Locale('en'), const Locale('zh', 'TW')]) {
    testWidgets('390pt · 1.0× · $locale: every highlight in both bars is '
        'the same width', (tester) async {
      applyLayoutCase(tester, (width: 390, scale: 1.0, locale: locale));
      await _pumpMain(tester);
      final main = _tabWidths(tester, 4);
      expect(main, everyElement(closeTo(main.first, 0.01)));
      await _pumpExplore(tester);
      final explore = _tabWidths(tester, 5);
      expect(explore, everyElement(closeTo(explore.first, 0.01)));
    });
  }

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: no overflow, and nothing clipped by the '
        'round ends', (tester) async {
      applyLayoutCase(tester, c);
      for (final tab in [WardrobeTab.home, WardrobeTab.tripPlanner]) {
        await _pumpMain(tester, current: tab);
        await tester.pumpAndSettle();
        _tabWidths(tester, 4);
        _expectNothingClipped(tester);
        _expectHighlightCentered(tester);
      }
      for (final tab in [ExploreTab.home, ExploreTab.inbox]) {
        await _pumpExplore(tester, current: tab);
        await tester.pumpAndSettle();
        _tabWidths(tester, 5);
        _expectNothingClipped(tester);
        _expectHighlightCentered(tester);
      }
    });
  }

  group('assistant button', () {
    Future<void> pumpWithStatus(
      WidgetTester tester,
      AgentStatus status, {
      VoidCallback? onOpen,
    }) => pumpApp(
      tester,
      Scaffold(
        body: Stack(
          children: [
            WardrobeNavBar(
              current: WardrobeTab.closet,
              onSelect: (_) {},
              onOpenAssistant: onOpen ?? () {},
              agentStatus: status,
            ),
          ],
        ),
      ),
    );

    testWidgets('a tap opens the assistant on every tab, with no menu', (
      tester,
    ) async {
      var opened = 0;
      await pumpWithStatus(tester, AgentStatus.idle, onOpen: () => opened++);
      await tester.tap(find.byType(AgentAvatar));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(find.byType(Dialog), findsNothing);
    });

    for (final (status, key) in [
      (AgentStatus.newSuggestion, AgentAvatar.suggestionDotKey),
      (AgentStatus.working, AgentAvatar.workingArcKey),
      (AgentStatus.ready, AgentAvatar.readyBadgeKey),
    ]) {
      testWidgets('$status shows only its own marker', (tester) async {
        await pumpWithStatus(tester, status);
        await tester.pump();
        for (final k in [
          AgentAvatar.suggestionDotKey,
          AgentAvatar.workingArcKey,
          AgentAvatar.readyBadgeKey,
        ]) {
          expect(find.byKey(k), k == key ? findsOneWidget : findsNothing);
        }
      });
    }

    testWidgets('idle shows no marker and names the assistant', (tester) async {
      await pumpWithStatus(tester, AgentStatus.idle);
      expect(find.byKey(AgentAvatar.suggestionDotKey), findsNothing);
      expect(find.byKey(AgentAvatar.workingArcKey), findsNothing);
      expect(find.byKey(AgentAvatar.readyBadgeKey), findsNothing);
      expect(find.bySemanticsLabel('Assistant'), findsOneWidget);
    });

    test('markAgentSeen clears a suggestion or result, not a running task', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(agentStatusProvider.notifier);
      for (final (from, to) in [
        (AgentStatus.newSuggestion, AgentStatus.idle),
        (AgentStatus.ready, AgentStatus.idle),
        (AgentStatus.working, AgentStatus.working),
      ]) {
        notifier.setAgentStatus(from);
        notifier.markAgentSeen();
        expect(container.read(agentStatusProvider), to);
      }
    });
  });
}
