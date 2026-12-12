import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/common/overlays/try_on_dialogs.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

// showStopWaitingDialog: the try-on wording by default, AI Styling's own
// wording when given, and closing itself once the work it asks about ends.

/// Opens the dialog from a button; [answers] collects what it returned.
Future<void> _open(
  WidgetTester tester,
  List<bool> answers, {
  bool advice = false,
  Future<void>? closeWhen,
}) async {
  await pumpApp(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) {
          final l10n = AppLocalizations.of(context);
          return TextButton(
            onPressed: () async => answers.add(
              await showStopWaitingDialog(
                context,
                title: advice ? l10n.aiStylingStopWaitingTitle : null,
                body: advice ? l10n.aiStylingStopWaitingBody : null,
                closeWhen: closeWhen,
              ),
            ),
            child: const Text('open'),
          );
        },
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(AppDialog), matching: find.text(text));

void main() {
  testWidgets('without copy: the try-on wording, as before', (tester) async {
    final answers = <bool>[];
    await _open(tester, answers);
    expect(_inDialog('Stop Waiting?'), findsOneWidget);
    expect(_inDialog('Stop Waiting'), findsOneWidget);
    expect(_inDialog('Keep Waiting'), findsOneWidget);
  });

  testWidgets('Stop Waiting answers true, Keep Waiting false', (tester) async {
    final answers = <bool>[];
    await _open(tester, answers, advice: true);
    await tester.tap(_inDialog('Keep Waiting'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(_inDialog('Stop Waiting'));
    await tester.pumpAndSettle();
    expect(answers, [false, true]);
  });

  testWidgets('closes itself, as Keep Waiting, when the work ends while it '
      'is open', (tester) async {
    final answers = <bool>[];
    final ended = Completer<void>();
    await _open(tester, answers, advice: true, closeWhen: ended.future);
    expect(find.byType(AppDialog), findsOneWidget);

    ended.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AppDialog), findsNothing);
    expect(answers, [false]);
    // Still on the page that opened it.
    expect(find.text('open'), findsOneWidget);
  });

  group('AI Styling copy', () {
    for (final (locale, title, body, stop, keep) in [
      (
        const Locale('en'),
        'Stop waiting?',
        'AI analysis may continue, and points may still be charged or '
            'refunded depending on the result.',
        'Stop Waiting',
        'Keep Waiting',
      ),
      (
        const Locale('zh', 'TW'),
        '停止等待？',
        'AI 分析仍可能繼續進行，並依結果扣除或退還點數。',
        '停止等待',
        '繼續等待',
      ),
      (
        const Locale('zh'),
        '停止等待？',
        'AI 分析仍可能继续进行，并根据结果扣除或退还点数。',
        '停止等待',
        '继续等待',
      ),
    ]) {
      testWidgets(locale.toLanguageTag(), (tester) async {
        tester.platformDispatcher.localesTestValue = [locale];
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await _open(tester, [], advice: true);
        expect(_inDialog(title), findsOneWidget);
        expect(_inDialog(body), findsOneWidget);
        expect(_inDialog(stop), findsOneWidget);
        expect(_inDialog(keep), findsOneWidget);
      });
    }
  });

  group('layout', () {
    setUpAll(loadAppFont);

    for (final c in layoutCases) {
      testWidgets('AI Styling copy fits at ${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c);
        await _open(tester, [], advice: true);
        final l10n = AppLocalizations.of(tester.element(find.text('open')));

        for (final text in [
          l10n.aiStylingStopWaitingTitle,
          l10n.aiStylingStopWaitingBody,
          l10n.stopWaiting,
          l10n.keepWaiting,
        ]) {
          final finder = _inDialog(text);
          expect(finder, findsOneWidget, reason: text);
          expect(isTruncated(tester, finder), isFalse, reason: text);
          expectNoBrokenWords(tester, finder);
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0), reason: text);
          expect(rect.right, lessThanOrEqualTo(c.width), reason: text);
        }
      });
    }
  });
}
