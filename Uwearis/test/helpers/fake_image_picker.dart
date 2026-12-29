import 'dart:async';

import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// The album: answers with [next] (null = cancelled), fails with [error],
/// or holds the pick until the test completes [held].
class FakeImagePicker extends ImagePickerPlatform
    with MockPlatformInterfaceMixin {
  String? next;
  Object? error;
  bool hold = false;
  Completer<XFile?>? held;
  int picks = 0;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) {
    picks++;
    if (hold) return (held = Completer<XFile?>()).future;
    if (error != null) return Future.error(error!);
    return Future.value(next == null ? null : XFile(next!));
  }
}
