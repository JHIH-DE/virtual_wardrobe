import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'debug_log.dart';

/// On-device guess of where the person is in a photo, in the photo's own
/// pixels (padded to take in the head and the whole outfit). Null when no
/// one is found, detection fails, or it takes longer than [timeout] — the
/// caller then just shows the whole photo.
Future<Rect?> detectPersonBounds(
  String imagePath, {
  // The first run loads two models (over a second on an emulator); the
  // preview drops a late result once the user has moved the photo.
  Duration timeout = const Duration(seconds: 4),
}) async {
  final detector = PoseDetector(
    options: PoseDetectorOptions(model: PoseDetectionModel.base),
  );
  try {
    final poses = await detector
        .processImage(InputImage.fromFilePath(imagePath))
        .timeout(timeout);
    if (poses.isEmpty) return null;
    final points = poses.first.landmarks.values
        .where((l) => l.likelihood >= 0.5)
        .map((l) => Offset(l.x, l.y))
        .toList();
    if (points.length < 6) return null;
    return _paddedBounds(points);
  } catch (e) {
    debugLog('detectPersonBounds failed: ${e.runtimeType}');
    return null;
  } finally {
    unawaited(detector.close().catchError((_) {}));
  }
}

/// Landmarks stop at the eyes and ankles, so the box grows more upward
/// (hair) and a little downward (shoes).
Rect _paddedBounds(List<Offset> points) {
  var left = points.first.dx, right = left;
  var top = points.first.dy, bottom = top;
  for (final p in points) {
    left = math.min(left, p.dx);
    right = math.max(right, p.dx);
    top = math.min(top, p.dy);
    bottom = math.max(bottom, p.dy);
  }
  final w = right - left, h = bottom - top;
  return Rect.fromLTRB(
    left - w * 0.25,
    top - h * 0.15,
    right + w * 0.25,
    bottom + h * 0.08,
  );
}

/// Pixel size of [imagePath] as Flutter draws it (EXIF orientation applied),
/// the same space the pose landmarks are in.
Future<Size?> readImageSize(String imagePath) {
  final completer = Completer<Size?>();
  final stream = FileImage(File(imagePath)).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      if (!completer.isCompleted) {
        completer.complete(
          Size(info.image.width.toDouble(), info.image.height.toDouble()),
        );
      }
      stream.removeListener(listener);
    },
    onError: (_, _) {
      if (!completer.isCompleted) completer.complete(null);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  return completer.future;
}

/// The [InteractiveViewer] transform that frames [person] (image pixels) in
/// a [viewport] showing an [imageSize] photo with [BoxFit.contain]. Null
/// when the person already fills most of the view, so there's nothing to
/// zoom.
Matrix4? personFocusTransform({
  required Size imageSize,
  required Size viewport,
  required Rect person,
  double maxScale = 4,
}) {
  final fitted = applyBoxFit(BoxFit.contain, imageSize, viewport).destination;
  final imageRect = Alignment.center.inscribe(fitted, Offset.zero & viewport);
  final k = imageRect.width / imageSize.width;
  final box = Rect.fromLTRB(
    imageRect.left + person.left * k,
    imageRect.top + person.top * k,
    imageRect.left + person.right * k,
    imageRect.top + person.bottom * k,
  ).intersect(imageRect);
  if (box.isEmpty) return null;

  final scale = math
      .min(viewport.width / box.width, viewport.height / box.height)
      .clamp(1.0, maxScale);
  if (scale < 1.15) return null;

  double clampOffset(double t, double extent) =>
      t.clamp(extent - extent * scale, 0.0);
  final tx = clampOffset(
    viewport.width / 2 - box.center.dx * scale,
    viewport.width,
  );
  final ty = clampOffset(
    viewport.height / 2 - box.center.dy * scale,
    viewport.height,
  );
  return Matrix4.identity()
    ..translateByDouble(tx, ty, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1);
}
