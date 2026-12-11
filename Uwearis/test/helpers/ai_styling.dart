import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/buttons/action_button.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';

/// Opens Create Outfit's AI Styling dialog from its toolbar menu. Plain
/// pumps: the page may have a spinner that never settles.
Future<void> openAiStylingDialog(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.auto_fix_high_outlined));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Taps the AI Styling dialog's Done (opening it first if needed), which
/// starts the run, and lets the dialog's exit transition finish. The
/// caller pumps afterwards.
Future<void> runAiStyling(WidgetTester tester) async {
  if (find.byType(AppDialog).evaluate().isEmpty) {
    await openAiStylingDialog(tester);
  }
  await tester.tap(
    find.descendant(
      of: find.byType(AppDialog),
      matching: find.byType(ActionButton),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}
