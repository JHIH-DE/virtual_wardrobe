import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../adaptive_side_layout.dart';
import '../buttons/text_action_bar.dart';

/// A card's title (and optional [subtitle]) with a text action whose tap box
/// sits [inset] from the card's top and end edges. Put it at the very top of
/// the card, outside the card's padding; the content below keeps
/// [cardPadding] (without its top).
///
/// The title keeps at least [cardPadding] from the card's edges, and is
/// centred on the action while they share a line. Once the title's longest
/// word no longer fits beside the action (enlarged text), the action moves
/// under the title.
class CardTitleLine extends StatelessWidget {
  final String title;
  final TextStyle titleStyle;
  final TextAction action;
  final Key? actionKey;
  final EdgeInsets cardPadding;
  final Widget? subtitle;
  final double subtitleGap;

  const CardTitleLine({
    super.key,
    required this.title,
    required this.titleStyle,
    required this.action,
    this.actionKey,
    required this.cardPadding,
    this.subtitle,
    this.subtitleGap = 0,
  });

  static const double inset = 4;
  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = DefaultTextStyle.of(context).style.merge(titleStyle);
    final button = TextActionButton(action, key: actionKey);
    final subtitle = this.subtitle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final actionWidth = TextActionButton.widthFor(action, scaler);
        final titleEnd = math.max(
          cardPadding.right,
          inset + actionWidth + _gap,
        );
        final besideAction =
            longestLatinWordWidth(title, style, scaler) <=
            constraints.maxWidth - cardPadding.left - titleEnd;
        final titleText = Text(title, style: titleStyle);
        if (!besideAction) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: cardPadding.copyWith(bottom: 0),
                child: titleText,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: inset),
                  child: button,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: cardPadding.copyWith(top: 0, bottom: 0),
                  child: subtitle,
                ),
            ],
          );
        }
        final lineHeight =
            scaler.scale(style.fontSize ?? 14) * (style.height ?? 1.2);
        // The button's tap box is padded out to kMinInteractiveDimension.
        final top = math.max(
          cardPadding.top,
          inset + (kMinInteractiveDimension - lineHeight) / 2,
        );
        return Stack(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: inset + kMinInteractiveDimension,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  cardPadding.left,
                  top,
                  cardPadding.right,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        right: titleEnd - cardPadding.right,
                      ),
                      child: titleText,
                    ),
                    if (subtitle != null) ...[
                      SizedBox(height: subtitleGap),
                      subtitle,
                    ],
                  ],
                ),
              ),
            ),
            Positioned(top: inset, right: inset, child: button),
          ],
        );
      },
    );
  }
}
