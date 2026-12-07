import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../adaptive_side_layout.dart';

/// A grey pill of mutually exclusive segments; the selected one is white.
/// Hugs its labels unless [expand] is set, which fills the available width
/// with equal-width segments — or, once a label's longest word no longer
/// fits an equal share (enlarged text), segments sized to their labels.
class SegmentedSwitch extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool expand;

  const SegmentedSwitch({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.expand = false,
  });

  static const double _height = 32;
  static const double _outerInset = 3;
  static const double _segmentPadding = 14;
  static const TextStyle _labelStyle = AppTextStyle.bold14;

  @override
  Widget build(BuildContext context) {
    if (!expand) return _buildPill(null);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final needs = [
          for (final label in labels)
            longestLatinWordWidth(label, _labelStyle, scaler) +
                _segmentPadding * 2,
        ];
        final available = constraints.maxWidth - (_outerInset + 1) * 2;
        final widest = needs.fold<double>(0, (a, b) => a > b ? a : b);
        final equal = widest * labels.length <= available;
        return _buildPill([
          for (final need in needs) equal ? 1 : (need * 10).round(),
        ]);
      },
    );
  }

  /// [flexes] null hugs the labels.
  Widget _buildPill(List<int>? flexes) {
    return Container(
      constraints: const BoxConstraints(minHeight: _height),
      padding: const EdgeInsets.all(_outerInset),
      decoration: BoxDecoration(
        color: AppColors.segmentedTrack,
        borderRadius: BorderRadius.circular(_height / 2),
      ),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: flexes != null ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < labels.length; i++)
              flexes != null
                  ? Expanded(
                      flex: flexes[i],
                      child: _buildSegment(labels[i], i),
                    )
                  : _buildSegment(labels[i], i),
          ],
        ),
      ),
    );
  }

  Widget _buildSegment(String label, int index) {
    final selected = index == selectedIndex;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelected(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: _segmentPadding),
          decoration: BoxDecoration(
            color: selected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(_height / 2),
          ),
          child: Text(
            label,
            maxLines: expand ? null : 1,
            textAlign: TextAlign.center,
            style: _labelStyle.copyWith(
              color: selected ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
