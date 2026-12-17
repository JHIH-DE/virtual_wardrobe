import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/buttons/circle_icon_button.dart';
import 'package:uwearis/features/widgets/common/buttons/text_action_bar.dart';
import 'package:uwearis/features/widgets/common/cards/app_card_shell.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

void main() {
  setUpAll(loadAppFont);

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: header fits beside its trailing action', (
      tester,
    ) async {
      applyLayoutCase(tester, c);
      late AppLocalizations l10n;
      await pumpApp(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Builder(
              builder: (context) {
                l10n = AppLocalizations.of(context);
                return AppCardShell(
                  title: l10n.finishOutfit,
                  subtitle: l10n.finishOutfitDescription,
                  trailing: PillButton(
                    icon: Icons.auto_awesome,
                    label: l10n.finishWithAi,
                    onPressed: () {},
                  ),
                  child: const SizedBox(key: Key('body'), height: 40),
                );
              },
            ),
          ),
        ),
      );

      final card = find.byType(AppCardShell);
      final title = find.text(l10n.finishOutfit);
      final subtitle = find.text(l10n.finishOutfitDescription);
      final pill = find.byType(PillButton);
      final body = find.byKey(const Key('body'));
      for (final f in [title, subtitle, pill, body]) {
        expectWithin(tester, f, card);
      }
      expectNoBrokenWords(tester, title);
      expectNoBrokenWords(tester, subtitle);
      expect(
        tester.getRect(subtitle).top,
        greaterThanOrEqualTo(tester.getRect(title).bottom),
      );
      expect(
        tester.getRect(pill).left,
        greaterThanOrEqualTo(tester.getRect(subtitle).right),
      );
      expect(
        tester.getRect(body).top,
        greaterThanOrEqualTo(tester.getRect(subtitle).bottom),
      );
      expect(
        tester.getRect(body).top,
        greaterThanOrEqualTo(tester.getRect(pill).bottom),
      );
    });
  }

  testWidgets('without a title it only wraps the child', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(body: AppCardShell(child: Text('Body'))),
    );
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('childFullWidth runs the child to the side edges, the header '
      'keeps the padding', (tester) async {
    const childKey = Key('child');
    await pumpApp(
      tester,
      const Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: AppCardShell(
            title: 'Title',
            padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
            childFullWidth: true,
            child: SizedBox(key: childKey, height: 40),
          ),
        ),
      ),
    );
    final card = tester.getRect(find.byType(AppCardShell));
    final child = tester.getRect(find.byKey(childKey));
    expect(child.left, card.left);
    expect(child.right, card.right);
    expect(child.bottom, card.bottom);
    expect(tester.getRect(find.text('Title')).left, card.left + 16);
  });

  testWidgets('a title-only card has no body gap', (tester) async {
    await pumpApp(tester, const Scaffold(body: AppCardShell(title: 'Title')));
    expect(find.text('Title'), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
  });

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: the action disc sits 12 from the top '
        'and right edges and the header keeps clear of it', (tester) async {
      applyLayoutCase(tester, c);
      var taps = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: AppCardShell(
              padding: const EdgeInsets.all(20),
              title: 'Your Style Taste',
              subtitle: 'A visual summary of your style preferences.',
              actionIcon: const Icon(Icons.info_outline),
              onAction: () => taps++,
              child: const SizedBox(height: 40),
            ),
          ),
        ),
      );

      final card = tester.getRect(find.byType(AppCardShell));
      final disc = tester.getRect(
        find.descendant(
          of: find.byType(CircleIconButton),
          matching: find.byType(InkWell),
        ),
      );
      expect(disc.top - card.top, 12);
      expect(card.right - disc.right, 12);
      for (final text in [
        'Your Style Taste',
        'A visual summary of your style preferences.',
      ]) {
        expect(
          tester.getRect(find.text(text)).right,
          lessThanOrEqualTo(disc.left),
        );
      }

      await tester.tap(find.byIcon(Icons.info_outline));
      expect(taps, 1);
    });
  }

  testWidgets('a title action sits 4 from the card\'s top and right edges, '
      'on the title line, above the subtitle', (tester) async {
    var taps = 0;
    await pumpApp(
      tester,
      Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: AppCardShell(
            title: 'Title',
            subtitle: 'Subtitle',
            titleAction: TextAction(
              icon: Icons.edit,
              label: 'Edit',
              onPressed: () => taps++,
            ),
            child: const Text('Body'),
          ),
        ),
      ),
    );
    final card = tester.getRect(find.byType(AppCardShell));
    final action = tester.getRect(find.byType(TextActionButton));
    final title = tester.getRect(find.text('Title'));
    final subtitle = tester.getRect(find.text('Subtitle'));
    expect(action.top - card.top, 4);
    expect(card.right - action.right, 4);
    expect(title.left - card.left, 14);
    expect(title.center.dy, closeTo(action.center.dy, 1));
    expect(title.right, lessThan(action.left));
    expect(subtitle.top - title.bottom, 10);
    expect(subtitle.left - card.left, 14);
    await tester.tap(find.text('Edit'));
    expect(taps, 1);
  });

  for (final c in layoutCases) {
    testWidgets('${describeCase(c)}: a title action never pulls the title '
        'into the card\'s padding', (tester) async {
      applyLayoutCase(tester, c);
      late AppLocalizations l10n;
      await pumpApp(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Builder(
              builder: (context) {
                l10n = AppLocalizations.of(context);
                return AppCardShell(
                  title: l10n.virtualModelSectionTitle,
                  subtitle: l10n.virtualModelSectionSubtitle,
                  titleAction: TextAction(
                    icon: Icons.edit_outlined,
                    label: l10n.edit,
                    onPressed: () {},
                  ),
                  child: const SizedBox(height: 40),
                );
              },
            ),
          ),
        ),
      );
      final card = tester.getRect(find.byType(AppCardShell));
      final title = tester.getRect(find.text(l10n.virtualModelSectionTitle));
      final subtitle = tester.getRect(
        find.text(l10n.virtualModelSectionSubtitle),
      );
      final action = tester.getRect(find.byType(TextActionButton));
      expect(title.top - card.top, greaterThanOrEqualTo(14));
      expect(title.left - card.left, 14);
      expect(card.right - title.right, greaterThanOrEqualTo(14));
      expect(title.overlaps(action), isFalse);
      expect(card.right - action.right, 4);
      expect(subtitle.top - title.bottom, greaterThanOrEqualTo(10 - 0.01));
      expectWithin(
        tester,
        find.byType(TextActionButton),
        find.byType(AppCardShell),
      );
      expectNoBrokenWords(tester, find.text(l10n.virtualModelSectionTitle));
    });
  }
}
