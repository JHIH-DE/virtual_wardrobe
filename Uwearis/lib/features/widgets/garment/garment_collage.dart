import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../data/garment.dart';
import 'garment_image.dart';

/// One row of [GarmentCollage]'s right column: a single garment, or two small
/// accessories side by side; [weight] is its share of the column's height.
typedef CollageRow = ({List<Garment> garments, double weight});

/// Stands in for an outfit's try-on photo when it has none: every garment,
/// filling whatever frame it's given. A wider left column holds the main
/// pieces — a dress alone; otherwise the outermost layer (an outer, else a
/// top) above the bottom. A narrower right column holds the rest: outers and
/// tops not on the left, small accessories two to a row, bags, then shoes.
/// With nothing for one of the columns it falls back to a grid.
class GarmentCollage extends StatelessWidget {
  final List<Garment> garments;

  const GarmentCollage({super.key, required this.garments});

  static const double _gap = 6;
  static const int _leftFlex = 3;
  static const int _rightFlex = 2;

  /// A paired row of small accessories against a single garment's row.
  static const double _pairWeight = 0.6;

  /// A shorter right column is centred at this height, so one or two
  /// garments don't stretch into tall strips.
  static const double _minRightWeight = 2.6;

  static int columnsFor(int count) => switch (count) {
    <= 1 => 1,
    <= 4 => 2,
    <= 9 => 3,
    _ => 4,
  };

  /// Left column height share: an outer is shorter than the bottom under it,
  /// a top a little less so.
  static double _leftWeight(Garment g) => switch (g.category) {
    GarmentCategory.outer => 2,
    GarmentCategory.top => 2.7,
    _ => 3,
  };

  static ({List<Garment> left, List<CollageRow> right}) splitColumns(
    List<Garment> garments,
  ) {
    List<Garment> of(GarmentCategory c) =>
        garments.where((g) => g.category == c).toList();
    final outers = of(GarmentCategory.outer);
    final tops = of(GarmentCategory.top);
    final bottoms = of(GarmentCategory.bottom);
    final onePieces = of(GarmentCategory.onePiece);
    final accessories = of(GarmentCategory.accessory);

    final List<Garment> left;
    if (onePieces.isNotEmpty) {
      left = [onePieces.first];
    } else {
      final outermost = outers.isNotEmpty ? outers.first : tops.firstOrNull;
      left = [?outermost, ...bottoms.take(1)];
    }
    bool onRight(Garment g) => !left.any((l) => identical(l, g));

    final small = [
      ...accessories.where((g) => !g.isBag),
      ...of(GarmentCategory.socks),
    ];
    final right = <CollageRow>[
      for (final g in [...outers, ...tops, ...bottoms, ...onePieces])
        if (onRight(g)) (garments: [g], weight: 1),
      for (var i = 0; i < small.length; i += 2)
        (
          garments: small.sublist(i, (i + 2).clamp(0, small.length)),
          weight: _pairWeight,
        ),
      for (final g in accessories.where((g) => g.isBag))
        (garments: [g], weight: 1),
      for (final g in of(GarmentCategory.shoes)) (garments: [g], weight: 1),
    ];
    return (left: left, right: right);
  }

  @override
  Widget build(BuildContext context) {
    final columns = splitColumns(garments);
    final Widget body;
    if (columns.left.isEmpty || columns.right.isEmpty) {
      body = _buildGrid([
        ...columns.left,
        for (final row in columns.right) ...row.garments,
      ]);
    } else {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: _leftFlex, child: _buildLeft(columns.left)),
          const SizedBox(width: _gap),
          Expanded(flex: _rightFlex, child: _buildRight(columns.right)),
        ],
      );
    }
    return ColoredBox(
      color: AppColors.interactiveArea,
      child: Padding(padding: const EdgeInsets.all(8), child: body),
    );
  }

  static int _flex(double weight) => (weight * 100).round();

  Widget _buildLeft(List<Garment> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: _gap),
          Expanded(
            flex: _flex(_leftWeight(items[i])),
            child: _buildCell(items[i]),
          ),
        ],
      ],
    );
  }

  Widget _buildRight(List<CollageRow> rows) {
    final total = rows.fold<double>(0, (sum, r) => sum + r.weight);
    final spare = total < _minRightWeight ? (_minRightWeight - total) / 2 : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (spare > 0) Spacer(flex: _flex(spare)),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: _gap),
          Expanded(
            flex: _flex(rows[i].weight),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < rows[i].garments.length; c++) ...[
                  if (c > 0) const SizedBox(width: _gap),
                  Expanded(child: _buildCell(rows[i].garments[c])),
                ],
              ],
            ),
          ),
        ],
        if (spare > 0) Spacer(flex: _flex(spare)),
      ],
    );
  }

  Widget _buildGrid(List<Garment> items) {
    final columns = columnsFor(items.length);
    final rows = <List<Garment>>[
      for (var i = 0; i < items.length; i += columns)
        items.sublist(i, (i + columns).clamp(0, items.length)),
    ];
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: _gap),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: _gap),
                  Expanded(
                    child: c < rows[r].length
                        ? _buildCell(rows[r][c])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  static Key cellKey(Garment g) => ValueKey(('garment-collage-cell', g.id));

  Widget _buildCell(Garment g) {
    return Padding(
      key: cellKey(g),
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, constraints) => GarmentImage(
          url: g.imageUrl,
          garmentId: g.id,
          cacheKey: g.imageCacheKey,
          memCacheWidth:
              (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .ceil(),
          fit: BoxFit.contain,
          borderRadius: 0,
        ),
      ),
    );
  }
}
