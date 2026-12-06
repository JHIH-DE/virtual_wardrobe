import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/widgets/common/cards/app_list_card.dart';
import 'package:uwearis/features/widgets/common/fields/picker_field.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

void main() {
  setUpAll(loadAppFont);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setUpFakeAuth();
  });

  // Create Outfit's AI Styling row (styled like Add Garment) opens a dialog
  // with temperature band and style picker fields and Done.
  for (final c in layoutCases) {
    testWidgets('the AI Styling row and dialog stay readable '
        'at ${describeCase(c)}', (tester) async {
      applyLayoutCase(tester, c, height: 3000);
      await pumpApp(
        tester,
        const CreateOutfitPage(),
        overrides: [
          garmentsProvider.overrideWith(() => SeededGarmentsNotifier(const [])),
        ],
      );
      await tester.pump();

      final l10n = AppLocalizations.of(
        tester.element(find.byType(CreateOutfitPage)),
      );
      final title = find.text(l10n.finishOutfit);
      final description = find.text(l10n.finishOutfitDescription);
      final row = find
          .ancestor(of: title, matching: find.byType(AppListCard))
          .first;
      expectNoBrokenWords(tester, title);
      expectNoBrokenWords(tester, description);
      expectWithin(tester, title, row);
      expectWithin(tester, description, row);

      await tester.tap(title);
      await tester.pumpAndSettle();

      final dialog = find.byType(AppDialog);
      expect(dialog, findsOneWidget);
      // No weather: both tiles read "Auto", temperature first.
      final temperatureValue = find
          .descendant(of: dialog, matching: find.text(l10n.temperatureAuto))
          .first;
      final styleValue = find
          .descendant(of: dialog, matching: find.text(l10n.styleAuto))
          .last;
      for (final value in [temperatureValue, styleValue]) {
        expectWithin(
          tester,
          value,
          find.ancestor(of: value, matching: find.byType(PickerField)).first,
        );
        expect(isTruncated(tester, value), isFalse);
      }
      expect(
        tester.getRect(temperatureValue).bottom,
        lessThanOrEqualTo(tester.getRect(styleValue).top),
      );
      final done = find.descendant(
        of: dialog,
        matching: find.text(l10n.doneLabel),
      );
      expect(done, findsOneWidget);
      expect(isTruncated(tester, done), isFalse);
    });
  }
}
