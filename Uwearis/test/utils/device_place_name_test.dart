import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/utils/device_place_name.dart';

void main() {
  const zhTW = Locale('zh', 'TW');
  const en = Locale('en');
  late List<String> calls;
  late DateTime clock;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls = [];
    clock = DateTime(2026, 12, 25);
    DevicePlaceNames.now = () => clock;
    DevicePlaceNames.lookup = (lat, lon, locale) async {
      calls.add(locale.toString());
      return [
        Placemark(locality: locale.toString() == 'zh-TW' ? '東京' : 'Tokyo'),
      ];
    };
  });

  tearDown(DevicePlaceNames.debugReset);

  group('nameFrom', () {
    test('prefers locality, then sub-administrative, then administrative', () {
      expect(
        DevicePlaceNames.nameFrom(tokyoName: 'T', [
          const Placemark(locality: 'A', administrativeArea: 'C'),
        ]),
        'A',
      );
      expect(
        DevicePlaceNames.nameFrom(tokyoName: 'T', [
          const Placemark(
            locality: ' ',
            subAdministrativeArea: 'B',
            administrativeArea: 'C',
          ),
        ]),
        'B',
      );
      expect(
        DevicePlaceNames.nameFrom(tokyoName: 'T', [
          const Placemark(administrativeArea: 'C'),
        ]),
        'C',
      );
    });

    test('is null when nothing is named', () {
      expect(DevicePlaceNames.nameFrom(tokyoName: 'T', []), isNull);
      expect(
        DevicePlaceNames.nameFrom(tokyoName: 'T', [
          const Placemark(country: 'JP'),
        ]),
        isNull,
      );
    });
  });

  group('Tokyo special wards', () {
    // Fields as iOS returned them (zh-TW) on 2026-12-25.
    Placemark jp(String admin, String loc, String postal) => Placemark(
      isoCountryCode: 'JP',
      administrativeArea: admin,
      locality: loc,
      postalCode: postal,
    );

    test('read as Tokyo', () {
      for (final p in [
        jp('東京', '千代田區', '100-0005'),
        jp('東京', '新宿區', '160-0022'),
        jp('Tokyo', 'Setagaya', '154-0017'),
        jp('東京', '千代田區', '100-6590'),
      ]) {
        expect(DevicePlaceNames.nameFrom([p], tokyoName: '東京都'), '東京都');
      }
    });

    test('leave other places alone', () {
      for (final (p, name) in [
        (jp('東京', '八王子市', '193-0931'), '八王子市'),
        (jp('東京', '大島町', '100-0101'), '大島町'),
        (jp('東京', '小笠原村', '100-2101'), '小笠原村'),
        (jp('大阪府', '大阪市', '530-0001'), '大阪市'),
        (jp('神奈川縣', '橫濱市', '220-0011'), '橫濱市'),
        (
          const Placemark(
            isoCountryCode: 'KR',
            administrativeArea: '首爾特別市',
            locality: '首爾特別市',
            postalCode: '140-000',
          ),
          '首爾特別市',
        ),
        (jp('東京', '千代田區', ''), '千代田區'),
      ]) {
        expect(DevicePlaceNames.nameFrom([p], tokyoName: '東京都'), name);
      }
    });
  });

  test('names Tokyo in the app language', () async {
    DevicePlaceNames.lookup = (lat, lon, locale) async => [
      const Placemark(
        isoCountryCode: 'JP',
        locality: 'Chiyoda',
        postalCode: '100-0005',
      ),
    ];
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, zhTW), '東京都');
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, en), 'Tokyo');
  });

  test('passes a hyphenated language tag to the geocoder', () async {
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, zhTW), '東京');
    expect(calls, ['zh-TW']);
  });

  test('caches per ~1 km and language', () async {
    await DevicePlaceNames.nameFor(35.681, 139.761, zhTW);
    expect(await DevicePlaceNames.nameFor(35.684, 139.764, zhTW), '東京');
    expect(calls, hasLength(1));

    expect(await DevicePlaceNames.nameFor(35.681, 139.761, en), 'Tokyo');
    expect(calls, hasLength(2));

    await DevicePlaceNames.nameFor(35.70, 139.761, zhTW);
    expect(calls, hasLength(3));
  });

  test('looks up again after 30 days', () async {
    await DevicePlaceNames.nameFor(35.68, 139.76, en);
    clock = clock.add(const Duration(days: 29));
    await DevicePlaceNames.nameFor(35.68, 139.76, en);
    expect(calls, hasLength(1));
    clock = clock.add(const Duration(days: 2));
    await DevicePlaceNames.nameFor(35.68, 139.76, en);
    expect(calls, hasLength(2));
  });

  test('a failure or empty result is null and not cached', () async {
    DevicePlaceNames.lookup = (lat, lon, locale) async {
      calls.add('x');
      throw Exception('no geocoder');
    };
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, en), isNull);

    DevicePlaceNames.lookup = (lat, lon, locale) async {
      calls.add('x');
      return [];
    };
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, en), isNull);
    expect(await DevicePlaceNames.nameFor(35.68, 139.76, en), isNull);
    expect(calls, hasLength(3));
  });

  testWidgets('gives up after the timeout', (tester) async {
    DevicePlaceNames.lookup = (lat, lon, locale) =>
        Completer<List<Placemark>>().future;
    String? result = 'pending';
    unawaited(
      DevicePlaceNames.nameFor(35.68, 139.76, en).then((v) => result = v),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(result, 'pending');
    await tester.pump(const Duration(seconds: 2));
    expect(result, isNull);
  });

  test('clearCache forgets names', () async {
    await DevicePlaceNames.nameFor(35.68, 139.76, en);
    await DevicePlaceNames.clearCache();
    await DevicePlaceNames.nameFor(35.68, 139.76, en);
    expect(calls, hasLength(2));
  });
}
