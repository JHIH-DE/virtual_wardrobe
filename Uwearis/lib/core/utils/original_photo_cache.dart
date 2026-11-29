import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debug_log.dart';

/// Disk cache for garments' original photos, kept apart from the shared image
/// cache so sign-out can empty it: originals are often photos of the user.
class OriginalPhotoCache {
  OriginalPhotoCache._();

  // Set before the first photo is shown, so a sign-out after a relaunch still
  // knows there is something to empty (and never opens the cache otherwise).
  static const _usedKey = 'garment_original_photo_cache_used';

  static BaseCacheManager? _manager;

  static BaseCacheManager get manager => _manager ??= CacheManager(
    Config('garmentOriginalPhotos', stalePeriod: const Duration(days: 7)),
  );

  /// The real one needs path_provider / sqflite platform channels.
  @visibleForTesting
  static set manager(BaseCacheManager value) => _manager = value;

  static Future<void> markUsed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_usedKey, true);
  }

  /// Empties the cache if anything may be in it. A failure leaves the marker,
  /// so the next sign-out tries again.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_usedKey) != true) return;
    try {
      await manager.emptyCache();
      await prefs.remove(_usedKey);
    } catch (e) {
      debugLog('OriginalPhotoCache.clear failed: $e');
    }
  }
}
