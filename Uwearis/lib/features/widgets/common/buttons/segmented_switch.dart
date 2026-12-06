import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../adaptive_side_layout.dart';

enum SegmentedSwitchVariant {
  /// White track, the selected segment filled dark.
  filled,

  /// Grey track, the selected segment a white pill; taller (Create Outfit's
  /// AI / Manual, Explore's Men / Women).
  soft,
}

/// A pill of mutually exclusive segments; the selected one is filled.
/// Hugs its labels unless [expand] is set, which fills the available width
/// with equal-width segments — or, once a label's longest word no longer
/// fits an equal share (enlarged text), segments sized to their labels.
class SegmentedSwitch extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool expand;
  final SegmentedSwitchVariant variant;

  const SegmentedSwitch({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.expand = false,
    this.variant = SegmentedSwitchVariant.filled,
  });

  static const double _segmentPadding = 14;

  bool get _soft => variant == SegmentedSwitchVariant.soft;
  double get _height => _soft ? 36 : 32;
  double get _outerInset => _soft ? 4 : 3;
  TextStyle get _labelStyle =>
      _soft ? AppTextStyle.bold16 : AppTextStyle.semibold14;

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
      constraints: BoxConstraints(minHeight: _height),
      padding: EdgeInsets.all(_outerInset),
      decoration: BoxDecoration(
        color: _soft ? AppColors.segmentedTrack : AppColors.surface,
        borderRadius: BorderRadius.circular(_height / 2),
        border: _soft ? null : Border.all(color: AppColors.borderSubtle),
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
            color: !selected
                ? Colors.transparent
                : _soft
                ? AppColors.surface
                : AppColors.primary,
            borderRadius: BorderRadius.circular(_height / 2),
          ),
          child: Text(
            label,
            maxLines: expand ? null : 1,
            textAlign: TextAlign.center,
            style: _labelStyle.copyWith(
              color: !selected
                  ? AppColors.textSecondary
                  : _soft
                  ? AppColors.textPrimary
                  : AppColors.textOnPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
