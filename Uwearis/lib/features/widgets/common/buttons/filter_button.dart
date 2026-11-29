import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../app_divider.dart';
import '../fields/selectable_chip.dart';
import '../overlays/picker_sheet.dart';
import 'action_disc_button.dart';

/// One labeled row of chips in [showChipGroupsSheet]. Owns its selection
/// logic, so an 'All'-sentinel group and a plain multi-select share the sheet.
class FilterGroup {
  final String label;
  final List<String> options;

  /// A chip's text for an option value; the value itself when null.
  final String Function(String option)? labelOf;
  final Set<String> Function() selected;
  final void Function(String option) onToggle;
  final String? emptyMessage;

  /// Pins [FilterButton.allOption] as the row's first chip, labelled
  /// `filterAll`. Set by [FilterGroup.toggleAll].
  final bool leadingAll;

  FilterGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.onToggle,
    this.labelOf,
    this.emptyMessage,
    this.leadingAll = false,
  });

  /// An 'All'-sentinel multi-select group; [onChanged] receives the next set
  /// computed by [FilterButton.toggleWithAll].
  factory FilterGroup.toggleAll({
    required String label,
    required List<String> options,
    required Set<String> Function() selected,
    required void Function(Set<String> next) onChanged,
    String Function(String option)? labelOf,
    String? emptyMessage,
  }) {
    return FilterGroup(
      label: label,
      options: options,
      labelOf: labelOf,
      selected: selected,
      onToggle: (option) =>
          onChanged(FilterButton.toggleWithAll(selected(), option)),
      emptyMessage: emptyMessage,
      leadingAll: true,
    );
  }
}

/// Filter icon button that opens a bottom sheet built from [groups].
class FilterButton extends StatelessWidget {
  final bool isFiltered;
  final List<FilterGroup> groups;

  const FilterButton({
    super.key,
    required this.isFiltered,
    required this.groups,
  });

  /// The "no filter" sentinel in a [FilterGroup.toggleAll] group.
  static const String allOption = 'All';

  /// Selecting 'All' clears the rest, selecting anything else clears 'All',
  /// and clearing the last selection falls back to 'All'.
  static Set<String> toggleWithAll(Set<String> current, String value) {
    if (value == allOption) return {allOption};
    final next = Set<String>.from(current)..remove(allOption);
    if (next.contains(value)) {
      next.remove(value);
      if (next.isEmpty) next.add(allOption);
    } else {
      next.add(value);
    }
    return next;
  }

  static const double _dotSize = 6;

  static const double _dotOffset =
      (AppDimens.toolbarHeight - ActionDisc.iconSize) / 2 + 0.5 - _dotSize / 2;

  void _openFilterSheet(BuildContext context) =>
      showChipGroupsSheet(context, groups: groups);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ActionDiscButton(
          icon: const Icon(
            Icons.filter_list,
            size: ActionDisc.iconSize,
            color: AppColors.icon,
          ),
          onPressed: () => _openFilterSheet(context),
        ),
        if (isFiltered)
          Positioned(
            left: _dotOffset,
            top: _dotOffset,
            child: Container(
              width: _dotSize,
              height: _dotSize,
              decoration: const BoxDecoration(
                color: AppColors.accent,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}

/// Grouped-chip multi-select sheet. No confirm button: selection applies
/// through each [FilterGroup.onToggle] as the user taps. [leading] sections
/// come before the groups (each opening with a [ChipSheetSectionHeader]) and
/// keep their own state; the sheet then grows to fit them.
Future<void> showChipGroupsSheet(
  BuildContext context, {
  required List<FilterGroup> groups,
  List<Widget> leading = const [],
}) {
  final l10n = AppLocalizations.of(context);
  final sections = <Widget Function(VoidCallback rebuild)>[
    for (final f in leading) (_) => f,
    for (final g in groups)
      (rebuild) => _ChipGroup(group: g, l10n: l10n, onChanged: rebuild),
  ];
  return showPickerSheet<void>(
    context,
    fitContent: leading.isNotEmpty,
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
    builder: (sheetContext) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        void rebuild() => setSheetState(() {});
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetDragHandle(),
              const SizedBox(height: 20),
              for (var i = 0; i < sections.length; i++) ...[
                sections[i](rebuild),
                if (i != sections.length - 1) const SizedBox(height: 32),
              ],
            ],
          ),
        );
      },
    ),
  );
}

/// A section title in [showChipGroupsSheet]: bold label, optional
/// [trailing] beside it, then a divider.
class ChipSheetSectionHeader extends StatelessWidget {
  final String label;
  final Widget? trailing;

  const ChipSheetSectionHeader(this.label, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final title = Text(label, style: AppTextStyle.bold16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (trailing == null)
          title
        else
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [title, trailing!],
          ),
        const AppDivider(
          topSpacing: 8,
          bottomSpacing: 12,
          color: AppColors.dividerSubtle,
        ),
      ],
    );
  }
}

class _ChipGroup extends StatelessWidget {
  final FilterGroup group;
  final AppLocalizations l10n;
  final VoidCallback onChanged;

  const _ChipGroup({
    required this.group,
    required this.l10n,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final rest = group.leadingAll
        ? group.options
              .where((o) => o != FilterButton.allOption)
              .toList(growable: false)
        : group.options;
    final options = group.leadingAll && rest.isNotEmpty
        ? [FilterButton.allOption, ...rest]
        : rest;
    final labelOf = group.labelOf ?? (String o) => o;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipSheetSectionHeader(group.label),
        rest.isEmpty
            ? Text(
                group.emptyMessage ??
                    l10n.noOptionsAvailable(group.label.toLowerCase()),
                style: AppTextStyle.regular14.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            : _JustifiedChips(
                options: options,
                labelOf: (o) => group.leadingAll && o == FilterButton.allOption
                    ? l10n.filterAll
                    : labelOf(o),
                pinFirst: group.leadingAll,
                selected: group.selected,
                onToggle: group.onToggle,
                onChanged: onChanged,
              ),
      ],
    );
  }
}

/// Lays chips out in rows, widest first, filling each row with the widest
/// chip that still fits before starting the next. A row is justified
/// edge-to-edge once it's mostly full; sparser rows stay left-aligned.
/// Widths are measured from a real layout pass (post-frame), so they follow
/// the font and text scale and a row can't overflow.
class _JustifiedChips extends StatefulWidget {
  final List<String> options;
  final String Function(String option) labelOf;
  final Set<String> Function() selected;
  final void Function(String option) onToggle;
  final VoidCallback onChanged;

  /// Keeps `options.first` first instead of in the widest-first order.
  final bool pinFirst;

  const _JustifiedChips({
    required this.options,
    required this.labelOf,
    required this.pinFirst,
    required this.selected,
    required this.onToggle,
    required this.onChanged,
  });

  @override
  State<_JustifiedChips> createState() => _JustifiedChipsState();
}

class _JustifiedChipsState extends State<_JustifiedChips> {
  static const _spacing = 10.0;
  static const _runSpacing = 8.0;

  static const _justifyFillRatio = 0.62;

  final Map<String, GlobalKey> _keys = {};
  Map<String, double>? _widths;
  TextScaler? _textScaler;

  @override
  void initState() {
    super.initState();
    _resetKeys();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler != _textScaler) {
      _textScaler = scaler;
      _remeasure();
    }
  }

  @override
  void didUpdateWidget(covariant _JustifiedChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameOptions(oldWidget.options, widget.options) ||
        oldWidget.pinFirst != widget.pinFirst) {
      _resetKeys();
      _remeasure();
    }
  }

  bool _sameOptions(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _resetKeys() {
    _keys
      ..clear()
      ..addEntries(widget.options.map((o) => MapEntry(o, GlobalKey())));
  }

  void _remeasure() {
    _widths = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (!mounted || _widths != null) return;
    final widths = <String, double>{};
    for (final opt in widget.options) {
      final renderObject = _keys[opt]?.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) return;
      widths[opt] = renderObject.size.width;
    }
    setState(() => _widths = widths);
  }

  List<List<String>> _layoutRows(Map<String, double> widths, double maxWidth) {
    double widthOf(String o) => widths[o]!.clamp(0, maxWidth).toDouble();

    final options = widget.options;
    final pinned = widget.pinFirst && options.isNotEmpty;
    final remaining = [...(pinned ? options.skip(1) : options)]
      ..sort((a, b) => widthOf(b).compareTo(widthOf(a)));

    final rows = <List<String>>[];
    var row = <String>[if (pinned) options.first];
    var used = pinned ? widthOf(options.first) : 0.0;
    while (remaining.isNotEmpty) {
      final gap = row.isEmpty ? 0.0 : _spacing;
      final i = remaining.indexWhere(
        (o) => used + gap + widthOf(o) <= maxWidth,
      );
      if (i == -1) {
        rows.add(row);
        row = [];
        used = 0;
        continue;
      }
      final opt = remaining.removeAt(i);
      row.add(opt);
      used += gap + widthOf(opt);
    }
    if (row.isNotEmpty) rows.add(row);
    return rows;
  }

  Widget _buildChip(String opt) {
    final selected = widget.selected().contains(opt);
    return SelectableChip(
      key: _keys[opt],
      label: widget.labelOf(opt),
      selected: selected,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      onTap: () {
        widget.onToggle(opt);
        widget.onChanged();
      },
    );
  }

  bool _shouldJustify(
    List<String> rowOptions,
    Map<String, double> widths,
    double maxWidth,
  ) {
    if (rowOptions.length < 2) return false;
    final natural =
        rowOptions.fold<double>(0, (w, o) => w + widths[o]!) +
        (rowOptions.length - 1) * _spacing;
    return natural >= maxWidth * _justifyFillRatio;
  }

  Widget _buildRow(
    List<String> rowOptions,
    Map<String, double> widths,
    double maxWidth,
  ) {
    if (_shouldJustify(rowOptions, widths, maxWidth)) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: rowOptions.map(_buildChip).toList(),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rowOptions.length; i++) ...[
          if (i != 0) const SizedBox(width: _spacing),
          _buildChip(rowOptions[i]),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = _widths;
        if (widths == null) {
          return Wrap(
            spacing: _spacing,
            runSpacing: _runSpacing,
            children: widget.options.map(_buildChip).toList(),
          );
        }
        final maxWidth = constraints.maxWidth;
        final rows = _layoutRows(widths, maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r != 0) const SizedBox(height: _runSpacing),
              _buildRow(rows[r], widths, maxWidth),
            ],
          ],
        );
      },
    );
  }
}
