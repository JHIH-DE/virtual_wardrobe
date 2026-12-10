import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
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
          onQuickAction: (_) {},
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

  testWidgets('only the selected tab keeps the pressed highlight', (
    tester,
  ) async {
    await _pumpMain(tester, current: WardrobeTab.closet);
    final highlight = Theme.of(
      tester.element(find.byType(NavBarTab).first),
    ).highlightColor;
    final fills = [
      for (final e in find.byType(NavBarTab).evaluate())
        ((tester
                    .widget<Ink>(
                      find.descendant(
                        of: find.byWidget(e.widget),
                        matching: find.byType(Ink),
                      ),
                    )
                    .decoration
                as BoxDecoration?)
            ?.color),
    ];
    expect(fills, [null, highlight, null, null]);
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
}
