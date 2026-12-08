import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/utils/person_focus.dart';

void main() {
  const viewport = Size(300, 400);
  // 600×800 photo → shown at half size, filling the viewport exactly.
  const imageSize = Size(600, 800);

  Rect shown(Matrix4 m, Rect imageRect) => MatrixUtils.transformRect(
    m,
    Rect.fromLTRB(
      imageRect.left / 2,
      imageRect.top / 2,
      imageRect.right / 2,
      imageRect.bottom / 2,
    ),
  );

  test('a small person in the middle is zoomed to fill the view', () {
    const person = Rect.fromLTWH(250, 300, 100, 200);
    final m = personFocusTransform(
      imageSize: imageSize,
      viewport: viewport,
      person: person,
    )!;
    final r = shown(m, person);
    expect(r.center.dx, closeTo(150, 0.5));
    expect(r.center.dy, closeTo(200, 0.5));
    expect(r.height, closeTo(400, 0.5));
  });

  test('a person near an edge never pulls the photo off that edge', () {
    const person = Rect.fromLTWH(0, 0, 100, 200);
    final m = personFocusTransform(
      imageSize: imageSize,
      viewport: viewport,
      person: person,
    )!;
    final photo = shown(m, Offset.zero & imageSize);
    expect(photo.left, closeTo(0, 0.5));
    expect(photo.top, closeTo(0, 0.5));
  });

  test('no zoom when the person already fills the view', () {
    const person = Rect.fromLTWH(20, 20, 560, 760);
    expect(
      personFocusTransform(
        imageSize: imageSize,
        viewport: viewport,
        person: person,
      ),
      isNull,
    );
  });

  test('zoom is capped at maxScale', () {
    const person = Rect.fromLTWH(295, 395, 10, 10);
    final m = personFocusTransform(
      imageSize: imageSize,
      viewport: viewport,
      person: person,
    )!;
    expect(m.getMaxScaleOnAxis(), closeTo(4, 1e-6));
  });
}
