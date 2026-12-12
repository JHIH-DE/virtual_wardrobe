import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/temperature_fit.dart';
import 'package:uwearis/features/widgets/outfit/outfit_tag_row.dart';
import 'package:uwearis/features/widgets/outfit/outfit_temperature_fit_tag.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';
import 'package:uwearis/l10n/generated/app_localizations_zh.dart';

void main() {
  final en = AppLocalizationsEn();
  final zhTw = AppLocalizationsZhTw();

  Outfit outfit(TemperatureFit? fit, TemperatureHint? hint) =>
      Outfit(id: 1, imageUrl: '', temperatureFit: fit, temperatureHint: hint);

  group('OutfitTemperatureFitTag.labelFor', () {
    test('near: which way it misses, in both languages', () {
      final cold = outfit(TemperatureFit.near, TemperatureHint.mayFeelCold);
      final warm = outfit(TemperatureFit.near, TemperatureHint.mayFeelWarm);
      expect(OutfitTemperatureFitTag.labelFor(en, cold), 'May feel cold');
      expect(OutfitTemperatureFitTag.labelFor(en, warm), 'May feel warm');
      expect(OutfitTemperatureFitTag.labelFor(zhTw, cold), '可能稍冷');
      expect(OutfitTemperatureFitTag.labelFor(zhTw, warm), '可能稍暖');
    });

    test('outside (a pinned outfit): too cold / warm, or just unsuited', () {
      expect(
        OutfitTemperatureFitTag.labelFor(
          en,
          outfit(TemperatureFit.outside, TemperatureHint.mayFeelCold),
        ),
        'May be too cold',
      );
      expect(
        OutfitTemperatureFitTag.labelFor(
          zhTw,
          outfit(TemperatureFit.outside, TemperatureHint.mayFeelWarm),
        ),
        '可能太熱',
      );
      expect(
        OutfitTemperatureFitTag.labelFor(
          en,
          outfit(TemperatureFit.outside, null),
        ),
        "May not suit today's temperature",
      );
    });

    test('nothing for comfortable, unknown, or near without a direction', () {
      for (final o in [
        outfit(TemperatureFit.comfortable, null),
        outfit(null, null),
        outfit(null, TemperatureHint.mayFeelCold),
        outfit(TemperatureFit.near, null),
      ]) {
        expect(OutfitTemperatureFitTag.labelFor(en, o), isNull);
      }
    });
  });

  group('OutfitTagsHeader.temperatureLabel (Outfit Details)', () {
    test('both ends, one open end, or none', () {
      expect(OutfitTagsHeader.temperatureLabel(en, 12, 20), '12°C - 20°C');
      expect(OutfitTagsHeader.temperatureLabel(en, null, 12), 'Below 12°C');
      expect(OutfitTagsHeader.temperatureLabel(en, 25, null), '25°C and above');
      expect(OutfitTagsHeader.temperatureLabel(zhTw, null, 12), '12°C 以下');
      expect(OutfitTagsHeader.temperatureLabel(zhTw, 25, null), '25°C 以上');
      expect(OutfitTagsHeader.temperatureLabel(en, null, null), isNull);
    });
  });
}
