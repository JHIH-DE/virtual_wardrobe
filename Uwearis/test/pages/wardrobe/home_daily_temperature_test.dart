import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/daily_outfit_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/core/providers/trips_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/daily_outfit_plan.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/temperature_fit.dart';
import 'package:uwearis/features/pages/wardrobe/today_outfit_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_home_page.dart';
import 'package:uwearis/features/widgets/common/buttons/accent_pill_button.dart';
import 'package:uwearis/features/widgets/common/carousel_dots_indicator.dart';
import 'package:uwearis/features/widgets/outfit/outfit_temperature_fit_tag.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

// Home's Today's Outfit under Outfit Temperature v2: options as returned
// (1–3, never padded), the near tag and day note, and the 422 empty states.

/// Serves [plan]; never fetches (Home's own refreshIfNeeded included).
class _PlanNotifier extends DailyOutfitNotifier {
  _PlanNotifier(this.plan);
  final DailyOutfitPlan plan;

  @override
  Future<DailyOutfitPlan> build() async => plan;

  @override
  Future<void> refreshIfNeeded() async {}

  @override
  Future<void> refresh({bool userInitiated = false}) async {}
}

class _Weather extends WeatherNotifier {
  @override
  Future<WeatherData> build() async => WeatherData(
    location: 'Test City',
    temp: 8,
    high: 10,
    low: 6,
    condition: 'Clear',
    weeklyCodes: const [],
    weeklyHighs: const [],
    weeklyLows: const [],
    timestamp: DateTime.now().millisecondsSinceEpoch,
  );

  @override
  Future<void> refreshIfStale() async {}
}

const _closet = [
  Garment(
    id: 1,
    name: 'Top',
    category: GarmentCategory.top,
    subCategory: 'T-Shirt',
    uploadUrl: '',
    objectName: '',
  ),
  Garment(
    id: 2,
    name: 'Bottom',
    category: GarmentCategory.bottom,
    subCategory: 'Jeans',
    uploadUrl: '',
    objectName: '',
  ),
  Garment(
    id: 3,
    name: 'Shoes',
    category: GarmentCategory.shoes,
    subCategory: 'Sneakers',
    uploadUrl: '',
    objectName: '',
  ),
];

/// No photo, so the option shows its garment collage (no network image).
Outfit _option(int id, {TemperatureFit? fit, TemperatureHint? hint}) => Outfit(
  id: id,
  groupId: id,
  imageUrl: '',
  garmentIds: const [1, 2, 3],
  temperatureFit: fit,
  temperatureHint: hint,
);

List<Override> _overrides(DailyOutfitPlan plan) => [
  dailyOutfitProvider.overrideWith(() => _PlanNotifier(plan)),
  weatherProvider.overrideWith(_Weather.new),
  garmentsProvider.overrideWith(() => SeededGarmentsNotifier(_closet)),
  profileProvider.overrideWith(SeededProfileNotifier.new),
  outfitsProvider.overrideWith(
    () => SeededOutfitsNotifier([_option(100), _option(101)]),
  ),
  tripsProvider.overrideWith(() => SeededTripsNotifier(const [])),
];

Future<void> _pumpHome(WidgetTester tester, DailyOutfitPlan plan) async {
  await pumpApp(
    tester,
    WardrobeHomePage(now: () => DateTime(2026, 12, 11, 9)),
    overrides: _overrides(plan),
  );
  await tester.pump();
  await tester.pump();
}

final _nearPlan = DailyOutfitPlan(
  [
    _option(1, fit: TemperatureFit.near, hint: TemperatureHint.mayFeelCold),
    _option(2, fit: TemperatureFit.near, hint: TemperatureHint.mayFeelWarm),
  ],
  temperatureStatus: TemperatureFit.near,
  feltTemperatureC: 9,
);

DailyOutfitPlan _shortage(
  DailyOutfitShortageReason reason, {
  DailyOutfitNeed? need,
  double? felt,
}) => DailyOutfitPlan(
  const [],
  shortage: DailyOutfitShortage(
    reason: reason,
    need: need,
    feltTemperatureC: felt,
  ),
);

/// Home keeps an animation running, so pumpAndSettle never settles.
Future<void> _swipeToNext(WidgetTester tester) async {
  await tester.ensureVisible(find.byType(PageView));
  await tester.pump();
  await tester.fling(find.byType(PageView), const Offset(-600, 0), 2000);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(setUpFakeAuth);

  group('options', () {
    for (final count in [1, 2, 3]) {
      testWidgets('$count comfortable option(s): that many pages, no tag or '
          'note', (tester) async {
        await _pumpHome(
          tester,
          DailyOutfitPlan([
            for (var i = 1; i <= count; i++)
              _option(i, fit: TemperatureFit.comfortable),
          ], temperatureStatus: TemperatureFit.comfortable),
        );

        expect(find.text("Today's Outfit"), findsOneWidget);
        if (count == 1) {
          expect(find.byType(CarouselDotsIndicator), findsNothing);
        } else {
          expect(
            tester
                .widget<CarouselDotsIndicator>(
                  find.byType(CarouselDotsIndicator),
                )
                .count,
            count,
          );
        }
        expect(find.text('May feel cold'), findsNothing);
        expect(find.text('May feel warm'), findsNothing);
        expect(
          find.text("Nothing fully suits today's temperature."),
          findsNothing,
        );
      });
    }

    testWidgets('a near-only day: the note under the title and each '
        "option's own tag", (tester) async {
      await _pumpHome(tester, _nearPlan);

      expect(
        find.text("Nothing fully suits today's temperature."),
        findsOneWidget,
      );
      expect(find.text('May feel cold'), findsOneWidget);

      await _swipeToNext(tester);
      expect(find.text('May feel warm'), findsOneWidget);
    });

    testWidgets('a comfortable day with a near alternative: its tag, no '
        'note', (tester) async {
      await _pumpHome(
        tester,
        DailyOutfitPlan([
          _option(1, fit: TemperatureFit.comfortable),
          _option(
            2,
            fit: TemperatureFit.near,
            hint: TemperatureHint.mayFeelWarm,
          ),
        ], temperatureStatus: TemperatureFit.comfortable),
      );
      expect(
        find.text("Nothing fully suits today's temperature."),
        findsNothing,
      );
      await _swipeToNext(tester);
      expect(find.text('May feel warm'), findsOneWidget);
    });

    testWidgets('near without a direction, or an unknown fit, has no tag', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        DailyOutfitPlan([
          _option(1, fit: TemperatureFit.near),
          _option(2),
        ], temperatureStatus: TemperatureFit.near),
      );
      expect(find.text('May feel cold'), findsNothing);
      expect(find.text('May feel warm'), findsNothing);
    });

    testWidgets("Today's Outfit shows the same tag on each option", (
      tester,
    ) async {
      await pumpApp(
        tester,
        const TodayOutfitPage(),
        overrides: _overrides(_nearPlan),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('May feel cold'), findsOneWidget);
    });
  });

  group('empty states (422 params)', () {
    final cases = <String, (DailyOutfitPlan, String, String)>{
      'temperature + warmer': (
        _shortage(
          DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.warmer,
          felt: 7.6,
        ),
        'Missing a warm outfit',
        'No outfit suits 8°C right now.',
      ),
      'temperature + lighter': (
        _shortage(
          DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.lighter,
          felt: 31,
        ),
        'Missing a light outfit',
        'No outfit suits 31°C right now.',
      ),
      'temperature + null need': (
        _shortage(DailyOutfitShortageReason.temperature, felt: -2),
        'No suitable outfit',
        "Create an outfit for today's temperature.",
      ),
      'temperature, temperature unknown': (
        _shortage(
          DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.warmer,
        ),
        'Missing a warm outfit',
        "Create an outfit for today's temperature.",
      ),
      // The backend can answer wardrobe for a user who has complete
      // outfits, so the copy never says "first".
      'wardrobe': (
        _shortage(DailyOutfitShortageReason.wardrobe, felt: 20),
        'Not enough outfits to choose from',
        'Create a complete outfit: a top and bottoms, or a one-piece.',
      ),
    };
    cases.forEach((name, c) {
      final (plan, title, message) = c;
      testWidgets('$name: its title, message and Create Outfit', (
        tester,
      ) async {
        await _pumpHome(tester, plan);
        expect(find.text("Today's Outfit"), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        expect(
          find.widgetWithText(AccentPillButton, 'Create Outfit'),
          findsOneWidget,
        );
        // Not padded with another outfit.
        expect(find.text('Your Latest Outfit'), findsNothing);
        expect(find.byType(PageView), findsNothing);
      });
    });

    testWidgets('no reason (older backend): the latest outfit, as before', (
      tester,
    ) async {
      await _pumpHome(tester, DailyOutfitPlan.empty);
      expect(find.text('Your Latest Outfit'), findsOneWidget);
      expect(find.text('Create Outfit'), findsNothing);
    });

    testWidgets('Traditional Chinese copy', (tester) async {
      tester.platformDispatcher.localesTestValue = [const Locale('zh', 'TW')];
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await _pumpHome(
        tester,
        _shortage(
          DailyOutfitShortageReason.temperature,
          need: DailyOutfitNeed.warmer,
          felt: 8,
        ),
      );
      expect(find.text('缺少保暖穿搭'), findsOneWidget);
      expect(find.text('目前沒有適合 8°C 的穿搭。'), findsOneWidget);
    });
  });

  group('layout', () {
    setUpAll(loadAppFont);

    for (final c in layoutCases) {
      testWidgets('near tag and note fit at ${describeCase(c)}', (
        tester,
      ) async {
        applyLayoutCase(tester, c, height: 2400);
        await _pumpHome(tester, _nearPlan);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(WardrobeHomePage)),
        );

        final note = find.text(l10n.dailyOutfitOnlyNearNote);
        expect(isTruncated(tester, note), isFalse);
        expectNoBrokenWords(tester, note);
        final tag = find.text(l10n.dailyOutfitMayFeelCold);
        expect(isTruncated(tester, tag), isFalse);
        expectWithin(
          tester,
          find.byType(OutfitTemperatureFitTag).first,
          find.byType(PageView),
        );
      });

      testWidgets('an empty state fits at ${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c, height: 2400);
        await _pumpHome(
          tester,
          _shortage(
            DailyOutfitShortageReason.temperature,
            need: DailyOutfitNeed.lighter,
            felt: 31,
          ),
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(WardrobeHomePage)),
        );

        final title = find.text(l10n.dailyOutfitNeedLighterTitle);
        expectNoBrokenWords(tester, title);
        final button = find.widgetWithText(AccentPillButton, l10n.createOutfit);
        expect(button, findsOneWidget);
        expect(tester.getRect(button).right, lessThanOrEqualTo(c.width));
        expect(tester.getRect(button).left, greaterThanOrEqualTo(0));
      });
    }
  });

  group('a pinned outfit', () {
    Outfit pinned({TemperatureFit? fit, TemperatureHint? hint}) => Outfit(
      id: 9,
      groupId: 9,
      imageUrl: '',
      garmentIds: const [1, 2, 3],
      temperatureFit: fit,
      temperatureHint: hint,
      isPinned: true,
    );

    testWidgets('comes first, marked Planned', (tester) async {
      await _pumpHome(
        tester,
        DailyOutfitPlan(
          [pinned(), _option(1)],
          pinStatus: DailyPinStatus.applied,
          pinnedOutfitId: 9,
        ),
      );

      expect(find.text('Planned'), findsOneWidget);
      expect(find.byType(OutfitTemperatureFitTag), findsNothing);
    });

    testWidgets('one outside the day says so beside Planned', (tester) async {
      await _pumpHome(
        tester,
        DailyOutfitPlan(
          [
            pinned(
              fit: TemperatureFit.outside,
              hint: TemperatureHint.mayFeelCold,
            ),
          ],
          pinStatus: DailyPinStatus.applied,
          pinnedOutfitId: 9,
        ),
      );

      expect(find.text('Planned'), findsOneWidget);
      expect(find.text('May be too cold'), findsOneWidget);
    });

    testWidgets('one that cannot be worn explains the other picks', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        DailyOutfitPlan(
          [_option(1), _option(2)],
          pinStatus: DailyPinStatus.unavailable,
          pinnedOutfitId: 9,
        ),
      );

      expect(
        find.text(
          "Today's planned outfit has an item that was deleted or that you "
          "don't own yet, so other outfits are shown.",
        ),
        findsOneWidget,
      );
      expect(find.text('Planned'), findsNothing);
    });

    group('layout', () {
      setUpAll(loadAppFont);
      for (final c in layoutCases) {
        testWidgets('the tags stay on the photo at ${describeCase(c)}', (
          tester,
        ) async {
          applyLayoutCase(tester, c, height: 2400);
          await _pumpHome(
            tester,
            DailyOutfitPlan(
              [
                pinned(
                  fit: TemperatureFit.outside,
                  hint: TemperatureHint.mayFeelWarm,
                ),
              ],
              pinStatus: DailyPinStatus.applied,
              pinnedOutfitId: 9,
            ),
          );
          final l10n = AppLocalizations.of(
            tester.element(find.byType(WardrobeHomePage)),
          );

          for (final label in [
            l10n.dailyOutfitPlanned,
            l10n.dailyOutfitMayBeTooWarm,
          ]) {
            expect(isTruncated(tester, find.text(label)), isFalse);
            expectWithin(tester, find.text(label), find.byType(PageView));
          }
        });
      }
    });
  });
}
