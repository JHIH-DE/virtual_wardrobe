import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/widgets/garment/garment_collage.dart';
import 'package:uwearis/features/widgets/garment/garment_image.dart';

import '../helpers/widget_harness.dart';

Garment _g(
  int id, [
  GarmentCategory category = GarmentCategory.top,
  String subCategory = '',
]) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: subCategory,
  uploadUrl: '',
  objectName: '',
);

void main() {
  test('more garments get more columns', () {
    expect([1, 2, 4, 5, 9, 10].map(GarmentCollage.columnsFor), [
      1,
      2,
      2,
      3,
      3,
      4,
    ]);
  });

  group('columns', () {
    const top = GarmentCategory.top;
    const bottom = GarmentCategory.bottom;
    const outer = GarmentCategory.outer;
    const shoes = GarmentCategory.shoes;
    const acc = GarmentCategory.accessory;
    List<int?> ids(List<Garment> gs) => [for (final g in gs) g.id];
    List<List<int?>> rows(List<CollageRow> rs) => [
      for (final r in rs) ids(r.garments),
    ];
    Garment bag(int id) => _g(id, acc, 'Tote Bags');

    test('with an outer: outer above the bottom; tops, then shoes', () {
      final split = GarmentCollage.splitColumns([
        _g(1, shoes),
        _g(2, top),
        _g(3, bottom),
        _g(4, outer),
        _g(5, top),
      ]);
      expect(ids(split.left), [4, 3]);
      expect(rows(split.right), [
        [2],
        [5],
        [1],
      ]);
    });

    test('without an outer: the top above the bottom; bag, then shoes', () {
      final split = GarmentCollage.splitColumns([
        _g(1, shoes),
        bag(2),
        _g(3, bottom),
        _g(4, top),
      ]);
      expect(ids(split.left), [4, 3]);
      expect(rows(split.right), [
        [2],
        [1],
      ]);
    });

    test('a dress alone on the left; the outer goes right', () {
      final split = GarmentCollage.splitColumns([
        _g(1, shoes),
        bag(2),
        _g(3, outer),
        _g(4, GarmentCategory.onePiece),
      ]);
      expect(ids(split.left), [4]);
      expect(rows(split.right), [
        [3],
        [2],
        [1],
      ]);
    });

    test('small accessories pair up in a shorter row before the bag', () {
      final split = GarmentCollage.splitColumns([
        _g(1, shoes),
        bag(2),
        _g(3, acc, 'Hats'),
        _g(4, acc, 'Necklaces'),
        _g(5, top),
        _g(6, bottom),
        _g(7, outer),
      ]);
      expect(ids(split.left), [7, 6]);
      expect(rows(split.right), [
        [5],
        [3, 4],
        [2],
        [1],
      ]);
      expect(split.right[1].weight, lessThan(split.right[0].weight));
    });
  });

  testWidgets('the left column is wider and every garment is shown', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Center(
        child: SizedBox(
          width: 300,
          height: 400,
          child: GarmentCollage(
            garments: [
              _g(1, GarmentCategory.outer),
              _g(2, GarmentCategory.bottom),
              _g(3, GarmentCategory.top),
              _g(4, GarmentCategory.shoes),
              _g(5, GarmentCategory.accessory),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(GarmentImage), findsNWidgets(5));
    final outer = tester.getRect(find.byKey(GarmentCollage.cellKey(_g(1))));
    final top = tester.getRect(find.byKey(GarmentCollage.cellKey(_g(3))));
    expect(outer.width, greaterThan(top.width));
    expect(top.left, greaterThan(outer.right));
  });

  testWidgets('with only one column\'s worth, every garment is shown in '
      'equal cells', (tester) async {
    await pumpApp(
      tester,
      Center(
        child: SizedBox(
          width: 300,
          height: 400,
          child: GarmentCollage(
            garments: [
              for (var i = 1; i <= 7; i++) _g(i, GarmentCategory.accessory),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(GarmentImage), findsNWidgets(7));
    final first = tester.getSize(find.byKey(GarmentCollage.cellKey(_g(1))));
    final last = tester.getSize(find.byKey(GarmentCollage.cellKey(_g(7))));
    expect(last.width, moreOrLessEquals(first.width, epsilon: 0.5));
    expect(last.height, moreOrLessEquals(first.height, epsilon: 0.5));
  });
}
