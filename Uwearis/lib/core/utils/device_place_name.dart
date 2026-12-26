import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/generated/app_localizations.dart';
import 'debug_log.dart';

/// A city name for a GPS position from the phone's own reverse geocoder
/// (CLGeocoder on iOS, the system Geocoder on Android). Display only: never
/// written to the profile or sent to the backend.
class DevicePlaceNames {
  DevicePlaceNames._();

  // v2: v1 named Tokyo's special wards instead of Tokyo.
  static const String _prefsKey = 'device_place_names_v2';
  static const Duration cacheMaxAge = Duration(days: 30);
  static const Duration lookupTimeout = Duration(seconds: 3);
  static const int _maxEntries = 50;

  @visibleForTesting
  static Future<List<Placemark>> Function(
    double latitude,
    double longitude,
    Locale locale,
  )
  lookup = _platformLookup;

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  @visibleForTesting
  static void debugReset() {
    lookup = _platformLookup;
    now = DateTime.now;
  }

  static Future<List<Placemark>> _platformLookup(
    double latitude,
    double longitude,
    Locale locale,
  ) =>
      Geocoding().placemarkFromCoordinates(latitude, longitude, locale: locale);

  /// Null when the geocoder is missing, fails, times out or names nothing.
  /// Results are cached per ~1 km and language, since CLGeocoder throttles
  /// frequent calls.
  static Future<String?> nameFor(
    double latitude,
    double longitude,
    Locale locale,
  ) async {
    final tag = locale.toLanguageTag();
    final key =
        '$tag|${latitude.toStringAsFixed(2)},${longitude.toStringAsFixed(2)}';
    final cached = await _readCache();
    final hit = cached[key];
    if (hit != null) return hit.name;

    String? name;
    try {
      // Android builds its locale with forLanguageTag(Locale.toString()),
      // which rejects `zh_TW`; a hyphenated tag works on both platforms.
      name = nameFrom(
        await lookup(latitude, longitude, Locale(tag)).timeout(lookupTimeout),
        tokyoName: lookupAppLocalizations(locale).tokyoMetropolis,
      );
    } catch (e) {
      debugLog('DevicePlaceNames: lookup failed (${e.runtimeType})');
      return null;
    }
    if (name == null) return null;
    await _writeCache({...cached, key: _Entry(name, now())});
    return name;
  }

  /// The first non-empty of locality, sub-administrative and administrative
  /// area: Japanese and Korean addresses often have no locality. Tokyo's
  /// special wards come back as the locality, so they read [tokyoName].
  @visibleForTesting
  static String? nameFrom(
    List<Placemark> placemarks, {
    required String tokyoName,
  }) {
    for (final p in placemarks) {
      if (isTokyoSpecialWard(p)) return tokyoName;
      for (final field in [
        p.locality,
        p.subAdministrativeArea,
        p.administrativeArea,
      ]) {
        final value = field?.trim();
        if (value != null && value.isNotEmpty) return value;
      }
    }
    return null;
  }

  /// Told by postal code, the same in every language: 100–179 is the 23
  /// wards, except 100-0100–100-5999 (the Izu and Ogasawara islands).
  @visibleForTesting
  static bool isTokyoSpecialWard(Placemark p) {
    if (p.isoCountryCode?.toUpperCase() != 'JP') return false;
    final digits = (p.postalCode ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length != 7) return false;
    final area = int.parse(digits.substring(0, 3));
    if (area < 100 || area > 179) return false;
    final rest = int.parse(digits.substring(3));
    return !(area == 100 && rest >= 100 && rest <= 5999);
  }

  /// Session end: the names trace where the device has been.
  static Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {}
  }

  static Future<Map<String, _Entry>> _readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return {};
      final decoded = json.decode(raw) as Map<String, dynamic>;
      final cutoff = now().subtract(cacheMaxAge);
      final entries = <String, _Entry>{};
      decoded.forEach((key, value) {
        if (value is! Map) return;
        final name = value['name'];
        final at = (value['at'] as num?)?.toInt();
        if (name is! String || name.isEmpty || at == null) return;
        final time = DateTime.fromMillisecondsSinceEpoch(at);
        if (time.isAfter(cutoff)) entries[key] = _Entry(name, time);
      });
      return entries;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _writeCache(Map<String, _Entry> entries) async {
    try {
      final newestFirst = entries.entries.toList()
        ..sort((a, b) => b.value.at.compareTo(a.value.at));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        json.encode({
          for (final e in newestFirst.take(_maxEntries))
            e.key: {
              'name': e.value.name,
              'at': e.value.at.millisecondsSinceEpoch,
            },
        }),
      );
    } catch (_) {}
  }
}

class _Entry {
  final String name;
  final DateTime at;
  const _Entry(this.name, this.at);
}
