import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/utils/original_photo_cache.dart';

class _RecordingCacheManager extends Fake implements BaseCacheManager {
  int emptied = 0;
  bool fail = false;

  @override
  Future<void> emptyCache() async {
    emptied++;
    if (fail) throw Exception('disk');
  }
}

void main() {
  late _RecordingCacheManager manager;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    manager = _RecordingCacheManager();
    OriginalPhotoCache.manager = manager;
  });

  test('clear leaves an unused cache unopened', () async {
    await OriginalPhotoCache.clear();
    expect(manager.emptied, 0);
  });

  test('clear empties a used cache once, then forgets it', () async {
    await OriginalPhotoCache.markUsed();
    await OriginalPhotoCache.clear();
    await OriginalPhotoCache.clear();
    expect(manager.emptied, 1);
  });

  test('a failed clear keeps the marker for the next sign-out', () async {
    await OriginalPhotoCache.markUsed();
    manager.fail = true;
    await OriginalPhotoCache.clear();
    manager.fail = false;
    await OriginalPhotoCache.clear();
    expect(manager.emptied, 2);
  });
}
