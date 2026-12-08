import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debug_log.dart';

/// Create Outfit's last "Generate AI try-on image" switch, on this device.
/// On until the user turns it off.
class GenerateTryOnPreference {
  static const _key = 'create_outfit_generate_try_on';

  static bool? _cached;

  /// Bumped by [write] and [clear]: a [read] that started before one of them
  /// must not put the older stored value back into [_cached].
  static int _version = 0;

  /// The value once [read] or [write] has run in this process, so Create
  /// Outfit can open on it without waiting (WardrobeShell reads it early).
  static bool? get cached => _cached;

  @visibleForTesting
  static void debugReset() {
    _cached = null;
    _version++;
  }

  static Future<bool> read() async {
    final version = _version;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getBool(_key) ?? true;
      if (version != _version) return _cached ?? stored;
      return _cached = stored;
    } catch (e) {
      debugLog('GenerateTryOnPreference.read: $e');
      return true;
    }
  }

  static Future<void> write(bool generateTryOn) async {
    _version++;
    _cached = generateTryOn;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, generateTryOn);
    } catch (e) {
      debugLog('GenerateTryOnPreference.write: $e');
    }
  }

  /// At sign-out, so the next account starts from the default.
  static Future<void> clear() async {
    _version++;
    _cached = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (e) {
      debugLog('GenerateTryOnPreference.clear: $e');
    }
  }
}
