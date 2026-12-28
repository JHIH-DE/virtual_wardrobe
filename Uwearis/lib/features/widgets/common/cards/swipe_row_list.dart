import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'swipe_action_card.dart';

/// Rows inside one card (each possibly in a [SwipeActionCard]), split by
/// hairlines; a slid row hides the ones beside it, since its own fill marks
/// it off. The card around it clips.
class SwipeRowList extends StatefulWidget {
  /// The hairlines' side inset, matching the rows' own.
  static const double inset = 16;

  final List<Widget> rows;

  const SwipeRowList({super.key, required this.rows});

  @override
  State<SwipeRowList> createState() => _SwipeRowListState();
}

class _SwipeRowListState extends State<SwipeRowList> {
  // By row key, since a keyed row (and its slid state) moves when a row is
  // added or removed above it; an unkeyed row's state stays at its index.
  final Set<Key> _slidRows = {};

  Key _rowKey(int index) => widget.rows[index].key ?? ValueKey(index);

  @override
  void didUpdateWidget(SwipeRowList oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = {for (var i = 0; i < widget.rows.length; i++) _rowKey(i)};
    _slidRows.removeWhere((k) => !keys.contains(k));
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows;
    const divider = Divider(
      height: 1,
      thickness: 1,
      indent: SwipeRowList.inset,
      endIndent: SwipeRowList.inset,
      color: AppColors.borderSubtle,
    );
    const hiddenDivider = Divider(
      height: 1,
      thickness: 1,
      color: Colors.transparent,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0)
            _slidRows.contains(_rowKey(i - 1)) || _slidRows.contains(_rowKey(i))
                ? hiddenDivider
                : divider,
          NotificationListener<SwipeActionSlideNotification>(
            // Moves the row's state with it when one above is removed.
            key: ValueKey(_rowKey(i)),
            onNotification: (n) {
              final key = _rowKey(i);
              setState(() {
                n.isSlid ? _slidRows.add(key) : _slidRows.remove(key);
              });
              return true;
            },
            child: rows[i],
          ),
        ],
      ],
    );
  }
}
