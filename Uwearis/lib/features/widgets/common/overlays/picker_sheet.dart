import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../app_divider.dart';
import '../app_svg_icon.dart';

/// The one title style of bottom sheets, and of each section in a sheet:
/// drag handle, title row (optional [trailing] action) and divider. Put the
/// content after it in the same [Column].
class PickerSheetHeader extends StatelessWidget {
  final String title;
  final String? description;
  final Widget? trailing;

  /// Under the title, above the divider — e.g. the sheet's filter tabs.
  final Widget? bottom;

  /// False for a second header further down the same sheet.
  final bool dragHandle;

  const PickerSheetHeader(
    this.title, {
    super.key,
    this.description,
    this.trailing,
    this.bottom,
    this.dragHandle = true,
  });

  @override
  Widget build(BuildContext context) {
    final titleText = Text(title, style: AppTextStyle.bold16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (dragHandle) ...[
          const SheetDragHandle(),
          const SizedBox(height: 20),
        ],
        if (trailing == null)
          titleText
        else
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              titleText,
              // A Material button is otherwise padded to 48, taller than a
              // chip's minTouchTarget.
              Theme(
                data: Theme.of(context).copyWith(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: trailing!,
              ),
            ],
          ),
        if (description != null) ...[
          const SizedBox(height: 4),
          Text(
            description!,
            style: AppTextStyle.regular14.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (bottom != null) ...[const SizedBox(height: 12), bottom!],
        const AppDivider(
          topSpacing: 8,
          bottomSpacing: 12,
          color: AppColors.dividerSubtle,
        ),
      ],
    );
  }
}

class SheetDragHandle extends StatelessWidget {
  const SheetDragHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.overlaySubtle,
          borderRadius: BorderRadius.circular(AppDimens.pillRadius),
        ),
      ),
    );
  }
}

/// Flutter caps a modal sheet at 9/16 of the screen; [fitContent] lets it
/// grow to its content (still below the status bar).
Future<T?> showPickerSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(20, 12, 20, 20),
  bool fitContent = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: fitContent,
    useSafeArea: fitContent,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppDimens.dialogRadius),
      ),
    ),
    builder: (sheetContext) =>
        Padding(padding: padding, child: builder(sheetContext)),
  );
}

/// One row of [showActionListSheet].
class SheetAction<T> {
  final T value;

  /// A Material/Lucide glyph, or [iconAsset] for an SVG one ([AppSvgIcon]);
  /// exactly one of the two.
  final IconData? icon;
  final String? iconAsset;
  final String label;

  const SheetAction({
    required this.value,
    this.icon,
    this.iconAsset,
    required this.label,
  }) : assert((icon == null) != (iconAsset == null));
}

/// A titled list of actions (icon + label); resolves to the tapped one's
/// value, or `null` if dismissed. [compact] puts the rows closer together.
Future<T?> showActionListSheet<T>(
  BuildContext context, {
  required String title,
  required List<SheetAction<T>> actions,
  bool compact = false,
}) {
  return showPickerSheet<T>(
    context,
    fitContent: true,
    padding: SingleChoiceList.sheetPadding,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SingleChoiceList.rowInset,
          ),
          child: PickerSheetHeader(title),
        ),
        for (final action in actions)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: SingleChoiceList.rowInset,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppDimens.cardRadius),
            ),
            minTileHeight: compact ? 48 : null,
            leading: action.iconAsset != null
                ? AppSvgIcon(action.iconAsset!, color: AppColors.icon)
                : Icon(action.icon, color: AppColors.icon),
            title: Text(action.label, style: AppTextStyle.regular16),
            onTap: () => Navigator.pop(sheetContext, action.value),
          ),
      ],
    ),
  );
}

/// Resolves to the tapped option, or `null` if dismissed.
Future<T?> showSingleChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required T? selected,
  required String Function(T) labelOf,
}) {
  return showPickerSheet<T>(
    context,
    fitContent: true,
    padding: SingleChoiceList.sheetPadding,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SingleChoiceList.rowInset,
          ),
          child: PickerSheetHeader(title),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [
              SingleChoiceList<T>(
                options: options,
                selected: selected,
                labelOf: labelOf,
                onSelected: (v) => Navigator.pop(sheetContext, v),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Radio rows — label left (bold when selected), radio right. A null
/// option can't be told from "nothing selected": wrap nullable values in a
/// record, e.g. `({StyleType? style})`.
///
/// Rows extend [rowInset] past the text on each side so the pressed
/// highlight doesn't end flush with the label; a sheet hosting the list uses
/// [sheetPadding] and indents its other content by [rowInset].
class SingleChoiceList<T> extends StatelessWidget {
  static const double rowInset = 12;
  static const EdgeInsets sheetPadding = EdgeInsets.fromLTRB(
    20 - rowInset,
    12,
    20 - rowInset,
    20,
  );

  final List<T> options;
  final T? selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  const SingleChoiceList({
    super.key,
    required this.options,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return RadioGroup<T>(
      groupValue: selected,
      onChanged: (v) {
        if (v != null) onSelected(v);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final option in options)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: rowInset),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppDimens.cardRadius),
              ),
              title: Text(
                labelOf(option),
                style: option == selected
                    ? AppTextStyle.bold16
                    : AppTextStyle.regular16,
              ),
              trailing: Radio<T>(value: option, activeColor: AppColors.accent),
              onTap: () => onSelected(option),
            ),
        ],
      ),
    );
  }
}
