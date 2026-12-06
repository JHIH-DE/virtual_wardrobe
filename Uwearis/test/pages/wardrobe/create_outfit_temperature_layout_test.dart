import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/weather_provider.dart';
import 'package:uwearis/data/outfit_temperature_band.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/widgets/common/fields/picker_field.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/ai_styling.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';
import '../../helpers/seeded_notifiers.dart';

/// Today's mean temperature is exactly [mean] (high == low == mean).
class _FixedWeather extends WeatherNotifier {
  _FixedWeather(this.mean);
  final int mean;

  @override
  Future<WeatherData> build() async => WeatherData(
    location: 'Test City',
    temp: mean.toDouble(),
    high: mean,
    low: mean,
    condition: 'Clear',
    weeklyCodes: const [0],
    weeklyHighs: [mean.toDouble()],
    weeklyLows: [mean.toDouble()],
    timestamp: DateTime.now().millisecondsSinceEpoch,
  );
}

/// One temperature inside each band, so every band name and range is shown.
const _temperatures = [-5, 5, 12, 17, 22, 27, 35];

void main() {
  setUpAll(loadAppFont);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setUpFakeAuth();
  });

  final cases = [
    ...layoutCases,
    for (final width in [385.0, 375.0, 360.0])
      for (final scale in [1.0, 1.3])
        (width: width, scale: scale, locale: const Locale('en')),
  ];
  for (final c in cases) {
    for (final t in _temperatures) {
      testWidgets('the band of $t°C reads in full inside its picker field at '
          '${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c, height: 3000);
        await pumpApp(
          tester,
          const CreateOutfitPage(),
          overrides: [
            garmentsProvider.overrideWith(
              () => SeededGarmentsNotifier(const []),
            ),
            weatherProvider.overrideWith(() => _FixedWeather(t)),
          ],
        );
        await tester.pump();
        await tester.pump();
        await openAiStylingDialog(tester);

        final l10n = AppLocalizations.of(
          tester.element(find.byType(CreateOutfitPage)),
        );
        final band = OutfitTemperatureBand.forTemperature(t.toDouble());
        final value = find.text(band.labelWithRange(l10n));
        final tile = find
            .ancestor(of: value, matching: find.byType(PickerField))
            .first;
        expectWithin(tester, value, tile);
        expect(isTruncated(tester, value), isFalse);
        expectNoBrokenWords(tester, value);
        // One line at the default size in Chinese. Longer English names and
        // the open ends ("29°C 以上") wrap the range below instead.
        final openEnded = band.minC == null || band.maxC == null;
        if (c.scale == 1.0 &&
            c.width == 390 &&
            c.locale.languageCode == 'zh' &&
            !openEnded) {
          expect(renderedLineCount(tester, value), 1);
        }
      });
    }
  }
}
