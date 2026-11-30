import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/outfit_temperature_band.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

void main() {
  group('forTemperature', () {
    test('a lower bound belongs to its band, an upper bound to the next', () {
      expect(OutfitTemperatureBand.forTemperature(-0.1).apiValue, 'freezing');
      expect(OutfitTemperatureBand.forTemperature(0).apiValue, 'cold');
      expect(OutfitTemperatureBand.forTemperature(19.9).apiValue, 'cool');
      expect(OutfitTemperatureBand.forTemperature(20).apiValue, 'mild');
      expect(OutfitTemperatureBand.forTemperature(28.9).apiValue, 'warm');
      expect(OutfitTemperatureBand.forTemperature(29).apiValue, 'hot');
    });

    test('the open ends take anything beyond them', () {
      expect(OutfitTemperatureBand.forTemperature(-40).apiValue, 'freezing');
      expect(OutfitTemperatureBand.forTemperature(45).apiValue, 'hot');
    });
  });

  test('representativeC is the middle, an open end counting 3°C wide', () {
    expect(OutfitTemperatureBand.freezing.representativeC, -1.5);
    expect(OutfitTemperatureBand.cold.representativeC, 5);
    expect(OutfitTemperatureBand.mild.representativeC, 22.5);
    expect(OutfitTemperatureBand.hot.representativeC, 30.5);
    for (final b in OutfitTemperatureBand.values) {
      expect(OutfitTemperatureBand.forTemperature(b.representativeC), b);
    }
  });

  test('rangeLabel', () {
    final l10n = AppLocalizationsEn();
    expect(OutfitTemperatureBand.freezing.rangeLabel(l10n), 'Below 0°C');
    expect(OutfitTemperatureBand.cool.rangeLabel(l10n), '15–20°C');
    expect(OutfitTemperatureBand.hot.rangeLabel(l10n), '29°C and above');
  });
}
