import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/style_profile_provider.dart';
import 'package:uwearis/core/providers/style_taste_provider.dart';
import 'package:uwearis/core/providers/temperature_coverage_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/data/style_profile.dart';
import 'package:uwearis/data/style_taste.dart';
import 'package:uwearis/data/temperature_coverage.dart';
import 'package:uwearis/features/widgets/common/buttons/segmented_switch.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_insights_page.dart';
import 'package:uwearis/features/widgets/outfit/temperature_coverage_card.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

final _l10n = AppLocalizationsEn();

/// Throws after a short delay: the page's AuthExpired listeners attach
/// post-frame, and an immediate throw would race ahead of them.
class _FailingStyleTasteNotifier extends StyleTasteProfileNotifier {
  @override
  Future<StyleTasteProfile> build() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    throw AuthExpiredException();
  }
}

class _SeededStyleTasteNotifier extends StyleTasteProfileNotifier {
  @override
  Future<StyleTasteProfile> build() async => const StyleTasteProfile(
    status: 'ready',
    summary: '',
    preferences: [
      StyleTastePreference(
        dimension: StyleTasteDimension.styleBalance,
        score: 0.8,
        confidence: 1,
        description: 'You mix styles freely.',
      ),
      StyleTastePreference(
        dimension: StyleTasteDimension.colorPairing,
        score: 0.3,
        confidence: 1,
      ),
      StyleTastePreference(
        dimension: StyleTasteDimension.fitPreference,
        score: 0.5,
        confidence: 1,
      ),
      StyleTastePreference(
        dimension: StyleTasteDimension.layering,
        score: 0.6,
        confidence: 1,
      ),
      StyleTastePreference(
        dimension: StyleTasteDimension.accessories,
        score: 0.2,
        confidence: 1,
      ),
    ],
  );
}

const _coverage = TemperatureCoverage(
  temperatureOffsetC: 0,
  usableOutfitCount: 7,
  enoughCount: 3,
  bands: [
    TemperatureBand(
      key: 'freezing',
      label: 'Freezing',
      minC: null,
      maxC: 0,
      outfitCount: 5,
      status: TemperatureCoverageStatus.enough,
    ),
    TemperatureBand(
      key: 'cool',
      label: 'Cool',
      minC: 15,
      maxC: 20,
      outfitCount: 0,
      status: TemperatureCoverageStatus.none,
    ),
    TemperatureBand(
      key: 'hot',
      label: 'Hot',
      minC: 29,
      maxC: null,
      outfitCount: 2,
      status: TemperatureCoverageStatus.few,
    ),
  ],
);

/// Counts fetches and never finishes one, like an AI analysis still running.
class _PendingStyleTasteNotifier extends StyleTasteProfileNotifier {
  static int builds = 0;

  @override
  Future<StyleTasteProfile> build() {
    builds++;
    return Completer<StyleTasteProfile>().future;
  }
}

class _RetryLaterStyleTasteNotifier extends StyleTasteProfileNotifier {
  @override
  Future<StyleTasteProfile> build() async => throw ApiException(
    statusCode: 503,
    errorCode: 'STYLE_TASTE_RETRY_LATER',
    message: '',
  );
}

class _DisabledStyleTasteNotifier extends StyleTasteProfileNotifier {
  @override
  Future<StyleTasteProfile> build() async => throw ApiException(
    statusCode: 503,
    errorCode: 'FEATURE_DISABLED',
    message: '',
  );
}

class _EmptyStyleProfileNotifier extends StyleProfileNotifier {
  @override
  Future<List<StyleProfileItem>> build() async => const [];
}

void main() {
  setUp(() {
    setUpFakeAuth();
    // clearSignedInSession() touches SharedPreferences, which never
    // resolves in a test binding without this.
    SharedPreferences.setMockInitialValues({});
  });

  // ErrorStateWidget renders nothing for AuthExpiredException, so the page
  // needs its own listener to prompt re-login.
  testWidgets('an AuthExpiredException on styleTasteProfileProvider shows the '
      'session-expired dialog instead of going blank', (tester) async {
    await pumpApp(
      tester,
      const OutfitInsightsPage(),
      overrides: [
        styleTasteProfileProvider.overrideWith(_FailingStyleTasteNotifier.new),
        styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
        temperatureCoverageProvider.overrideWith((ref) async => _coverage),
      ],
    );
    await tester.pump();
    // Past the override's delay plus AuthExpiredHandler's async chain.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.text(_l10n.sessionExpiredTitle), findsOneWidget);
  });

  // Restarting the fetch would make the backend run the AI analysis again.
  testWidgets('reopening while the style taste fetch is still running does '
      'not start another', (tester) async {
    _PendingStyleTasteNotifier.builds = 0;
    final open = ValueNotifier(true);
    addTearDown(open.dispose);
    await pumpApp(
      tester,
      Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: open,
          builder: (_, isOpen, _) =>
              isOpen ? const OutfitInsightsPage() : const SizedBox.shrink(),
        ),
      ),
      overrides: [
        styleTasteProfileProvider.overrideWith(_PendingStyleTasteNotifier.new),
        styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
        temperatureCoverageProvider.overrideWith((ref) async => _coverage),
      ],
    );
    await tester.pump();
    await tester.pump();
    expect(_PendingStyleTasteNotifier.builds, 1);

    open.value = false;
    await tester.pump();
    open.value = true;
    await tester.pump();
    await tester.pump();

    expect(_PendingStyleTasteNotifier.builds, 1);
  });

  testWidgets('a failure cooldown says to try again later instead of '
      '"Failed to Load"', (tester) async {
    await pumpApp(
      tester,
      const OutfitInsightsPage(),
      overrides: [
        styleTasteProfileProvider.overrideWith(
          _RetryLaterStyleTasteNotifier.new,
        ),
        styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
        temperatureCoverageProvider.overrideWith((ref) async => _coverage),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text(_l10n.outfitInsightsRetryLater), findsOneWidget);
    expect(find.text(_l10n.failedToLoad), findsNothing);
    // Retrying now would hit the same cooldown.
    expect(find.text(_l10n.retry), findsNothing);
  });

  testWidgets('a paused AI feature says so, with no Retry and no network '
      'error', (tester) async {
    await pumpApp(
      tester,
      const OutfitInsightsPage(),
      overrides: [
        styleTasteProfileProvider.overrideWith(_DisabledStyleTasteNotifier.new),
        styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
        temperatureCoverageProvider.overrideWith((ref) async => _coverage),
      ],
    );
    await tester.pumpAndSettle();

    expect(find.text(_l10n.featureTemporarilyDisabled), findsOneWidget);
    expect(find.text(_l10n.failedToLoad), findsNothing);
    expect(find.text(_l10n.errorNoConnection), findsNothing);
    expect(find.text(_l10n.retry), findsNothing);
  });

  group('sections', () {
    Future<void> pumpPage(
      WidgetTester tester, {
      Size size = const Size(390, 844),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpApp(
        tester,
        const OutfitInsightsPage(),
        overrides: [
          styleTasteProfileProvider.overrideWith(_SeededStyleTasteNotifier.new),
          styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
          outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
          temperatureCoverageProvider.overrideWith((ref) async => _coverage),
        ],
      );
      await tester.pumpAndSettle();
    }

    testWidgets('one list, no Style / Temperature switch: Style Profile and '
        'Style Distribution first, then Outfits by Temperature', (
      tester,
    ) async {
      await pumpPage(tester, size: const Size(390, 2400));

      expect(find.byType(SegmentedSwitch), findsNothing);
      final temperature = tester
          .getTopLeft(find.text(_l10n.temperatureCoverageCardTitle))
          .dy;
      final radar = tester.getTopLeft(find.text('Style Profile')).dy;
      final distribution = tester
          .getTopLeft(find.text(_l10n.styleProfileCardTitle))
          .dy;
      expect(radar, lessThan(distribution));
      expect(distribution, lessThan(temperature));
    });

    testWidgets('the style section loads in place above the temperature '
        'card', (tester) async {
      await pumpApp(
        tester,
        const OutfitInsightsPage(),
        overrides: [
          styleTasteProfileProvider.overrideWith(
            _PendingStyleTasteNotifier.new,
          ),
          styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
          outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
          temperatureCoverageProvider.overrideWith((ref) async => _coverage),
        ],
      );
      await tester.pump();
      await tester.pump();

      expect(find.text(_l10n.temperatureCoverageCardTitle), findsOneWidget);
      expect(find.byType(LoadingOverlay), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(LoadingOverlay)).dy,
        lessThan(tester.getTopLeft(find.byType(TemperatureCoverageCard)).dy),
      );
      expect(find.text('Style Profile'), findsNothing);
    });

    testWidgets('Outfits by Temperature lists each band with only its count '
        '— no header, add link or + icon', (tester) async {
      await pumpPage(tester);

      for (final name in ['Freezing', 'Cool', 'Hot']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Below 0°C'), findsOneWidget);
      expect(find.text('15–20°C'), findsOneWidget);
      expect(find.text('29°C and above'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Outfits'), findsNothing);
      expect(find.textContaining('Add'), findsNothing);
      expect(find.byIcon(Icons.add_circle_outline), findsNothing);
      expect(
        find.descendant(
          of: find.byType(TemperatureCoverageCard),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(TemperatureCoverageCard),
          matching: find.byTooltip(_l10n.moreInfo),
        ),
        findsNothing,
      );
    });

    testWidgets('Style Insights unfold on the Style Profile card from Show '
        'Style Insights, with no info button or dialog', (tester) async {
      await pumpPage(tester, size: const Size(390, 2400));
      expect(find.byTooltip(_l10n.moreInfo), findsNothing);
      expect(find.text('You mix styles freely.'), findsNothing);
      expect(find.text(_l10n.hideStyleInsights), findsNothing);

      await tester.tap(find.text(_l10n.showStyleInsights));
      await tester.pumpAndSettle();
      expect(find.byType(AppDialog), findsNothing);
      expect(find.text('You mix styles freely.'), findsOneWidget);
      expect(find.text(_l10n.hideStyleInsights), findsOneWidget);
      // The radar's own label plus the insight row's title.
      expect(find.text('Color Pairing'), findsNWidgets(2));

      await tester.tap(find.text(_l10n.hideStyleInsights));
      await tester.pumpAndSettle();
      expect(find.text('You mix styles freely.'), findsNothing);
      expect(find.text(_l10n.showStyleInsights), findsOneWidget);
    });

    testWidgets('the list ends clear of the bottom safe area', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetPadding);
      await pumpPage(tester);
      final list = tester.widget<ListView>(find.byType(ListView).first);
      expect((list.padding! as EdgeInsets).bottom, 24 + 34);
    });
  });

  group('enlarged text', () {
    setUpAll(loadAppFont);
    for (final c in layoutCases) {
      testWidgets('every section lays out at ${describeCase(c)}', (
        tester,
      ) async {
        applyLayoutCase(tester, c);
        await pumpApp(
          tester,
          const OutfitInsightsPage(),
          overrides: [
            styleTasteProfileProvider.overrideWith(
              _SeededStyleTasteNotifier.new,
            ),
            styleProfileProvider.overrideWith(_EmptyStyleProfileNotifier.new),
            outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
            temperatureCoverageProvider.overrideWith((ref) async => _coverage),
          ],
        );
        await tester.pumpAndSettle();
        final isEn = c.locale.languageCode == 'en';
        expect(tester.takeException(), isNull);

        // Radar axis titles stay whole, beside the plot or in its list.
        for (final title
            in isEn
                ? ['Style Balance', 'Color Pairing', 'Fit Preference']
                : ['風格平衡', '色彩搭配', '版型偏好']) {
          final finder = find.text(title);
          await tester.scrollUntilVisible(finder, 200);
          expect(finder, findsOneWidget);
          expect(isTruncated(tester, finder), isFalse);
          expectNoBrokenWords(tester, finder);
          // At the default size every title sits beside its vertex on one line.
          if (c.width == 390 && c.scale == 1.0) {
            expect(renderedLineCount(tester, finder), 1);
          }
        }

        final show = find.text(isEn ? 'Show Style Insights' : '顯示風格分析');
        await tester.ensureVisible(show);
        await tester.pumpAndSettle();
        await tester.tap(show);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final title = find.text(isEn ? 'Fit Preference' : '版型偏好').last;
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        expect(isTruncated(tester, title), isFalse);
        expectNoBrokenWords(tester, title);
        final hide = find.text(isEn ? 'Hide Style Insights' : '收起風格分析');
        await tester.ensureVisible(hide);
        await tester.pumpAndSettle();
        expect(isTruncated(tester, hide), isFalse);
        expectNoBrokenWords(tester, hide);

        final range = find.text(isEn ? '15–20°C' : '15~20°C');
        await tester.scrollUntilVisible(range, 200);
        expect(renderedLineCount(tester, range), 1);
        expect(isTruncated(tester, find.text('Cool')), isFalse);
      });
    }
  });
}
