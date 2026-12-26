import 'package:flutter/cupertino.dart';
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

  /// A colour dot shown before an option's label; none when null.
  final Color? Function(String option)? swatchOf;

  /// Paints an option's dot instead of [swatchOf] when non-null.
  final Gradient? Function(String option)? swatchGradientOf;
  final Set<String> Function() selected;
  final void Function(String option) onToggle;
  final String? emptyMessage;

  /// Shows [FilterButton.allOption] as a chip beside the group's title,
  /// labelled `filterAll`. Set by [FilterGroup.toggleAll].
  final bool leadingAll;

  FilterGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.onToggle,
    this.labelOf,
    this.swatchOf,
    this.swatchGradientOf,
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
    Color? Function(String option)? swatchOf,
    Gradient? Function(String option)? swatchGradientOf,
    String? emptyMessage,
  }) {
    return FilterGroup(
      label: label,
      options: options,
      labelOf: labelOf,
      swatchOf: swatchOf,
      swatchGradientOf: swatchGradientOf,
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

  /// Sections above the chip groups, e.g. a [FilterSwitchSection].
  final List<Widget> leading;

  const FilterButton({
    super.key,
    required this.isFiltered,
    required this.groups,
    this.leading = const [],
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
      showChipGroupsSheet(context, groups: groups, leading: leading);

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
                color: AppColors.emphasis,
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

/// An on/off filter in [showChipGroupsSheet]: its label as the section
/// title with a switch beside it. Keeps its own value while the sheet is
/// open; [onChanged] applies it.
class FilterSwitchSection extends StatefulWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const FilterSwitchSection({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  State<FilterSwitchSection> createState() => _FilterSwitchSectionState();
}

class _FilterSwitchSectionState extends State<FilterSwitchSection> {
  late bool _value = widget.value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(child: Text(widget.label, style: AppTextStyle.bold16)),
          const SizedBox(width: 12),
          CupertinoSwitch(
            value: _value,
            activeTrackColor: AppColors.accent,
            onChanged: (next) {
              setState(() => _value = next);
              widget.onChanged(next);
            },
          ),
        ],
      ),
    );
  }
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

  static const _chipPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 8);

  Widget _buildChip(
    String option,
    String label, {
    Color? swatch,
    Gradient? swatchGradient,
  }) {
    return SelectableChip(
      label: label,
      swatch: swatch,
      swatchGradient: swatchGradient,
      selected: group.selected().contains(option),
      padding: _chipPadding,
      onTap: () {
        group.onToggle(option);
        onChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final rest = group.leadingAll
        ? group.options
              .where((o) => o != FilterButton.allOption)
              .toList(growable: false)
        : group.options;
    final labelOf = group.labelOf ?? (String o) => o;
    final showAll = group.leadingAll && rest.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipSheetSectionHeader(
          group.label,
          trailing: showAll
              ? _buildChip(FilterButton.allOption, l10n.filterAll)
              : null,
        ),
        rest.isEmpty
            ? Text(
                group.emptyMessage ??
                    l10n.noOptionsAvailable(group.label.toLowerCase()),
                style: AppTextStyle.regular14.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            : Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  for (final o in rest)
                    _buildChip(
                      o,
                      labelOf(o),
                      swatch: group.swatchOf?.call(o),
                      swatchGradient: group.swatchGradientOf?.call(o),
                    ),
                ],
              ),
      ],
    );
  }
}
