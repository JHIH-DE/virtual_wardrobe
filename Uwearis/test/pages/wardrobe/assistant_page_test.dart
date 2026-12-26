import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/style_profile_provider.dart';
import 'package:uwearis/core/providers/style_taste_provider.dart';
import 'package:uwearis/core/providers/temperature_coverage_provider.dart';
import 'package:uwearis/core/utils/user_acknowledgement.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/style_profile.dart';
import 'package:uwearis/data/style_taste.dart';
import 'package:uwearis/data/temperature_coverage.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_insights_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_input_bar.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

class _SeededStyleTasteNotifier extends StyleTasteProfileNotifier {
  @override
  Future<StyleTasteProfile> build() async =>
      const StyleTasteProfile(status: 'ready', summary: '', preferences: []);
}

class _EmptyStyleProfileNotifier extends StyleProfileNotifier {
  @override
  Future<List<StyleProfileItem>> build() async => const [];
}

/// Wardrobe Insights' reads fail; the tests only check that it opens.
final _backend = MockClient((request) async {
  return jsonResponse({
    'success': false,
    'error_code': 'X',
    'message': 'x',
  }, status: 404);
});

void main() {
  setUpAll(loadAppFont);
  setUp(setUpFakeAuth);

  Future<void> pumpAssistant(WidgetTester tester, List<Outfit> outfits) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      const AssistantPage(),
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(outfits)),
        garmentsProvider.overrideWith(() => SeededGarmentsNotifier([])),
        styleTasteProfileProvider.overrideWith(_SeededStyleTasteNotifier.new),
        styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
        temperatureCoverageProvider.overrideWith(
          (ref) async => const TemperatureCoverage(
            temperatureOffsetC: 0,
            usableOutfitCount: 0,
            enoughCount: 3,
            bands: [],
          ),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();
  }

  final anOutfit = Outfit(id: 1, imageUrl: '', garmentIds: const [1]);

  testWidgets('Outfit Insights is offered only once there is an outfit', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await pumpAssistant(tester, const []);
      expect(find.text('Wardrobe Insights'), findsOneWidget);
      expect(find.text('Outfit Insights'), findsNothing);
    }, () => _backend);
  });

  testWidgets('Wardrobe Insights opens its page', (tester) async {
    await http.runWithClient(() async {
      await pumpAssistant(tester, const []);
      await tester.tap(find.text('Wardrobe Insights'));
      await tester.pumpAndSettle();
      expect(find.byType(WardrobeInsightsPage), findsOneWidget);
    }, () => _backend);
  });

  testWidgets('Outfit Insights opens as a full-screen page and back returns '
      'to the assistant', (tester) async {
    await http.runWithClient(() async {
      await pumpAssistant(tester, [anOutfit]);
      await tester.tap(find.text('Outfit Insights'));
      await tester.pumpAndSettle();

      expect(find.byType(OutfitInsightsPage), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(OutfitInsightsPage), findsNothing);
      expect(find.byType(AssistantPage), findsOneWidget);
    }, () => _backend);
  });

  testWidgets('declining AI consent keeps Outfit Insights closed', (
    tester,
  ) async {
    UserAcknowledgement.debugGrantedOverride = false;
    addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
    await http.runWithClient(() async {
      await pumpAssistant(tester, [anOutfit]);
      await tester.tap(find.text('Outfit Insights'));
      await tester.pumpAndSettle();
      expect(find.text('How AI Features Use Your Data'), findsOneWidget);

      await tester.tap(find.text('Not Now'));
      await tester.pumpAndSettle();
      expect(find.byType(OutfitInsightsPage), findsNothing);
      expect(find.byType(AssistantPage), findsOneWidget);
    }, () => _backend);
  });

  testWidgets('without a voice handler (release builds) the bar has no mic', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: AssistantInputBar(
          controller: controller,
          onSend: () {},
          onStop: () {},
          maxLength: 2000,
        ),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Voice input'), findsNothing);
  });

  testWidgets('send shows only once there is text; the mic (debug builds) is '
      'always there and says voice input is coming soon', (tester) async {
    await http.runWithClient(() async {
      await pumpAssistant(tester, const []);
      expect(find.byTooltip('Voice input'), findsOneWidget);
      expect(find.byTooltip('Send'), findsNothing);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Send'), findsNothing, reason: 'blank only');

      await tester.enterText(find.byType(TextField), 'What to wear?');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Send'), findsOneWidget);
      expect(find.byTooltip('Voice input'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Send'), findsNothing);

      await tester.tap(find.byTooltip('Voice input'));
      await tester.pump();
      expect(find.text('Voice input is coming soon.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    }, () => _backend);
  });

  group('layout', () {
    for (final c in layoutCases) {
      testWidgets('shortcut cards share one height, Insights rows stay '
          'whole: ${describeCase(c)}', (tester) async {
        await http.runWithClient(() async {
          await pumpAssistant(tester, [anOutfit]);
          applyLayoutCase(tester, c, height: 1600);
          await tester.pumpAndSettle();
          final l10n = lookupAppLocalizations(c.locale);

          final cards =
              [
                l10n.assistantAddGarment,
                l10n.assistantStyleOutfit,
                l10n.assistantPrepareTrip,
                l10n.assistantScheduleOutfit,
              ].map(
                (label) => find
                    .ancestor(
                      of: find.text(label),
                      matching: find.byType(InkWell),
                    )
                    .first,
              );
          final heights = cards.map((f) => tester.getSize(f).height).toSet();
          expect(heights, hasLength(1));
          for (final label in [
            l10n.assistantAddGarment,
            l10n.assistantPrepareTrip,
            l10n.wardrobeInsights,
            l10n.outfitInsights,
            l10n.assistantGreeting,
          ]) {
            expect(isTruncated(tester, find.text(label)), isFalse);
            expectNoBrokenWords(tester, find.text(label));
          }
        }, () => _backend);
      });
    }
  });
}
