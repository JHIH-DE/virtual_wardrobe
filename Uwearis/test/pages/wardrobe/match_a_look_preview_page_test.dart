import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/pages/wardrobe/match_a_look_preview_page.dart';

import '../../helpers/widget_harness.dart';

void main() {
  late bool closed;
  late String? result;

  Future<void> openPreview(WidgetTester tester) async {
    closed = false;
    result = null;
    await pumpApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await MatchALookPreviewPage.show(context, '/tmp/look.jpg');
            closed = true;
          },
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(MatchALookPreviewPage), findsOneWidget);
    expect(closed, isFalse, reason: 'nothing starts until confirmed');
  }

  testWidgets('Match This Look returns the shown photo', (tester) async {
    await openPreview(tester);
    await tester.tap(find.text('Match This Look'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(result, '/tmp/look.jpg');
    await _letDetectionTimeOut(tester);
  });

  testWidgets('going back returns null', (tester) async {
    await openPreview(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(result, isNull);
    await _letDetectionTimeOut(tester);
  });
}

/// No ML Kit plugin in tests: person detection only ends at its timeout.
Future<void> _letDetectionTimeOut(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 4));
