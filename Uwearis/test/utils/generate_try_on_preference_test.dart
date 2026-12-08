import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/utils/generate_try_on_preference.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('defaults to on', () async {
    expect(await GenerateTryOnPreference.read(), isTrue);
  });

  test('keeps the last value until cleared', () async {
    await GenerateTryOnPreference.write(false);
    expect(await GenerateTryOnPreference.read(), isFalse);
    await GenerateTryOnPreference.clear();
    expect(await GenerateTryOnPreference.read(), isTrue);
  });

  test(
    'cached holds the value once read or written, none after clear',
    () async {
      SharedPreferences.setMockInitialValues({
        'create_outfit_generate_try_on': false,
      });
      expect(GenerateTryOnPreference.cached, isNull);
      await GenerateTryOnPreference.read();
      expect(GenerateTryOnPreference.cached, isFalse);
      await GenerateTryOnPreference.write(true);
      expect(GenerateTryOnPreference.cached, isTrue);
      await GenerateTryOnPreference.clear();
      expect(GenerateTryOnPreference.cached, isNull);
    },
  );

  test('a read that finishes after a write keeps the written value', () async {
    SharedPreferences.setMockInitialValues({
      'create_outfit_generate_try_on': false,
    });
    GenerateTryOnPreference.debugReset();
    final reading = GenerateTryOnPreference.read();
    final writing = GenerateTryOnPreference.write(true);
    expect(await reading, isTrue);
    await writing;
    expect(GenerateTryOnPreference.cached, isTrue);
  });

  test('a read that finishes after clear leaves nothing cached', () async {
    SharedPreferences.setMockInitialValues({
      'create_outfit_generate_try_on': false,
    });
    GenerateTryOnPreference.debugReset();
    final reading = GenerateTryOnPreference.read();
    final clearing = GenerateTryOnPreference.clear();
    await reading;
    await clearing;
    expect(GenerateTryOnPreference.cached, isNull);
  });
}
