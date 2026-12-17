import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../buttons/circle_icon_button.dart';
import '../buttons/text_action_bar.dart';
import '../section_header.dart';
import 'card_title_line.dart';

/// Shared white-card chrome (radius, padding, resting shadow), with an
/// optional header ([title], [subtitle], [trailing]) above [child].
///
/// A card-level icon action ([actionIcon] — info, more, edit) is always the
/// glass-disc [CircleIconButton] pinned 12 from the card's top and right
/// edges, like `TripCard`'s "⋮". Pass it here rather than as [trailing].
class AppCardShell extends StatelessWidget {
  final Widget? child;
  final String? title;
  final String? subtitle;

  /// Sits to the right of [title] / [subtitle], vertically centered.
  final Widget? trailing;

  /// A text action on [title]'s line, laid out by [CardTitleLine];
  /// [subtitle] runs below it.
  final TextAction? titleAction;
  final Key? titleActionKey;

  /// Usually an [Icon].
  final Widget? actionIcon;
  final VoidCallback? onAction;
  final String? actionTooltip;

  final EdgeInsetsGeometry padding;

  final double blurRadius;

  /// [Clip.antiAlias] when [child] paints its own background to the edge.
  final Clip clipBehavior;

  /// [child] runs to the card's side edges, past [padding]'s left and right
  /// (rows that paint their own shape edge to edge); the header keeps them.
  final bool childFullWidth;

  /// Between the header and [child].
  final double headerGap;

  /// A section above the header, across the card's full width (past
  /// [padding]). Not with [actionIcon].
  final Widget? top;

  const AppCardShell({
    super.key,
    this.child,
    this.title,
    this.subtitle,
    this.trailing,
    this.titleAction,
    this.titleActionKey,
    this.actionIcon,
    this.onAction,
    this.actionTooltip,
    this.padding = const EdgeInsets.all(14),
    this.blurRadius = 8,
    this.clipBehavior = Clip.none,
    this.childFullWidth = false,
    this.headerGap = AppDimens.cardHeaderGap,
    this.top,
  }) : assert(child != null || title != null),
       assert(
         actionIcon == null || trailing == null,
         'A card has either an icon action or a trailing widget',
       ),
       assert(
         titleAction == null ||
             (title != null &&
                 trailing == null &&
                 actionIcon == null &&
                 !childFullWidth),
         'A title action needs a title, and replaces the trailing widget and '
         'the icon action',
       ),
       assert(
         actionIcon == null || top == null,
         'The icon action is pinned to the card\'s top, over a top section',
       );

  /// Disc inset from the card's top and right edges.
  static const _actionInset = 12.0;
  static const _actionDiscSize = 32.0;

  @override
  Widget build(BuildContext context) {
    final actionIcon = this.actionIcon;
    final Widget padded;
    final titleAction = this.titleAction;
    if (titleAction != null) {
      final insets = padding.resolve(Directionality.of(context));
      final subtitle = this.subtitle;
      final child = this.child;
      padded = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTitleLine(
            title: title!,
            titleStyle: SectionHeader.titleStyle,
            action: titleAction,
            actionKey: titleActionKey,
            cardPadding: insets,
            subtitle: subtitle == null
                ? null
                : SectionHeader.subtitleText(subtitle),
            subtitleGap: SectionHeader.subtitleGap,
          ),
          Padding(
            padding: insets.copyWith(top: 0),
            child: child == null
                ? null
                : Padding(
                    padding: EdgeInsets.only(top: headerGap),
                    child: child,
                  ),
          ),
        ],
      );
    } else if (childFullWidth && title != null && child != null) {
      final insets = padding.resolve(Directionality.of(context));
      padded = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: insets.copyWith(bottom: 0),
            child: _buildWithHeader(actionIcon, withChild: false),
          ),
          SizedBox(height: headerGap),
          child!,
          SizedBox(height: insets.bottom),
        ],
      );
    } else {
      padded = Padding(
        padding: padding,
        child: title == null ? child! : _buildWithHeader(actionIcon),
      );
    }
    final top = this.top;
    final Widget body = top == null
        ? padded
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [top, padded],
          );
    return Container(
      width: double.infinity,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowResting,
            blurRadius: blurRadius,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: actionIcon == null
          ? body
          : Stack(
              children: [
                body,
                Positioned(
                  top: 0,
                  right: 0,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: _actionInset,
                      right: _actionInset,
                    ),
                    child: CircleIconButton(
                      icon: actionIcon,
                      onPressed: onAction,
                      tooltip: actionTooltip,
                      size: _actionDiscSize,
                      discAlignment: Alignment.topRight,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildWithHeader(Widget? actionIcon, {bool withChild = true}) {
    final trailing = this.trailing;
    final child = this.child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: SectionHeader(title: title!, subtitle: subtitle),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing],
            if (actionIcon != null)
              Builder(
                builder: (context) {
                  final right = padding
                      .resolve(Directionality.of(context))
                      .right;
                  return SizedBox(
                    width: math.max(
                      0,
                      _actionInset + _actionDiscSize + 8 - right,
                    ),
                  );
                },
              ),
          ],
        ),
        if (withChild && child != null) ...[SizedBox(height: headerGap), child],
      ],
    );
  }
}
