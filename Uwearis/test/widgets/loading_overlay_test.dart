import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/app/theme/app_colors.dart';
import 'package:uwearis/features/widgets/common/buttons/bottom_action_button.dart';
import 'package:uwearis/features/widgets/common/overlays/dialog_glass_panel.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';

void main() {
  Future<void> pumpOverPage(WidgetTester tester, {VoidCallback? onCancel}) {
    return tester.pumpWidget(
      MaterialApp(
        home: Stack(
          children: [
            Scaffold(
              extendBody: true,
              body: const SizedBox.expand(),
              bottomNavigationBar: BottomActionButton(
                label: 'Create Version',
                onPressed: () {},
              ),
            ),
            Positioned.fill(
              child: LoadingOverlay(
                label: 'Generating…',
                actionLabel: 'Cancel',
                onAction: onCancel ?? () {},
              ),
            ),
          ],
        ),
      ),
    );
  }

  testWidgets('the label and the action sit below the spinner', (tester) async {
    await pumpOverPage(tester);

    final label = tester.getRect(find.textContaining('Generating'));
    // The spinner is the overlay's fixed 90×90 box.
    final spinner = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is SizedBox && w.width == 90 && w.height == 90,
      ),
    );
    final cancel = tester.getRect(find.text('Cancel'));
    expect(label.top, greaterThanOrEqualTo(spinner.bottom));
    expect(cancel.top, greaterThan(label.bottom));
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('the spinner and label stay where an overlay without an '
      'action has them', (tester) async {
    await pumpOverPage(tester);
    final withAction = tester.getCenter(find.textContaining('Generating'));

    await tester.pumpWidget(
      const MaterialApp(home: LoadingOverlay(label: 'Generating…')),
    );
    final without = tester.getCenter(find.textContaining('Generating'));

    expect(withAction, without);
  });

  testWidgets('the action is a frosted glass pill hugging its label', (
    tester,
  ) async {
    await pumpOverPage(tester);

    final text = tester.getSize(find.text('Cancel')).width;
    final pill = tester.getSize(
      find.ancestor(
        of: find.text('Cancel'),
        matching: find.byType(DialogGlassPanel),
      ),
    );
    expect(pill.width, moreOrLessEquals(text + 48, epsilon: 1));
    expect(pill.height, 40);
  });

  testWidgets('tapping the action calls it', (tester) async {
    var cancelled = 0;
    await pumpOverPage(tester, onCancel: () => cancelled++);

    await tester.tap(find.text('Cancel'));
    expect(cancelled, 1);
  });

  testWidgets('frosted adds the white wash; the default stays clear', (
    tester,
  ) async {
    Color? washOf() => tester
        .widget<Container>(
          find
              .descendant(
                of: find.byType(LoadingOverlay),
                matching: find.byType(Container),
              )
              .first,
        )
        .color;

    await tester.pumpWidget(
      const MaterialApp(home: LoadingOverlay(label: 'Generating…')),
    );
    expect(washOf(), Colors.transparent);

    await tester.pumpWidget(
      const MaterialApp(
        home: LoadingOverlay(label: 'Generating…', frosted: true),
      ),
    );
    expect(washOf(), AppColors.scrimFrost);
  });
}
