import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/date_locale.dart';
import 'app_divider.dart';

/// One month as a Sunday-first grid under a "‹ December 2026 ›" header and
/// the weekday initials. The caller draws each day ([dayBuilder]) and owns
/// which month shows ([onMonthChanged]).
class MonthCalendar extends StatelessWidget {
  /// Any day of the month to show.
  final DateTime month;
  final ValueChanged<DateTime> onMonthChanged;

  /// Bounds of the arrows (any day of those months); null = unbounded.
  final DateTime? firstMonth;
  final DateTime? lastMonth;

  /// Width / height of a day cell.
  final double dayAspectRatio;

  /// Hairlines under the weekday row and between weeks (Outfit Calendar).
  final bool showWeekDividers;
  final Widget Function(BuildContext context, DateTime day) dayBuilder;

  const MonthCalendar({
    super.key,
    required this.month,
    required this.onMonthChanged,
    required this.dayBuilder,
    this.firstMonth,
    this.lastMonth,
    this.dayAspectRatio = 1,
    this.showWeekDividers = false,
  });

  static int _monthIndex(DateTime d) => d.year * 12 + d.month;

  @override
  Widget build(BuildContext context) {
    final shown = DateTime(month.year, month.month);
    final first = firstMonth;
    final last = lastMonth;
    final canGoBack = first == null || _monthIndex(shown) > _monthIndex(first);
    final canGoForward = last == null || _monthIndex(shown) < _monthIndex(last);
    final material = MaterialLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: material.previousMonthTooltip,
              onPressed: canGoBack
                  ? () => onMonthChanged(DateTime(shown.year, shown.month - 1))
                  : null,
            ),
            Expanded(
              child: Text(
                DateFormat.yMMMM(dateLocaleOf(context)).format(shown),
                style: AppTextStyle.bold16,
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: material.nextMonthTooltip,
              onPressed: canGoForward
                  ? () => onMonthChanged(DateTime(shown.year, shown.month + 1))
                  : null,
            ),
          ],
        ),
        Row(
          children: [
            for (final label in material.narrowWeekdays)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: AppTextStyle.regular14.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (showWeekDividers)
          const AppDivider(topSpacing: 8, bottomSpacing: 0)
        else
          const SizedBox(height: 4),
        _buildWeeks(context, shown),
      ],
    );
  }

  Widget _buildWeeks(BuildContext context, DateTime shown) {
    final daysInMonth = DateTime(shown.year, shown.month + 1, 0).day;
    final leadingBlanks = shown.weekday % 7;
    final weekCount = ((leadingBlanks + daysInMonth) / 7).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var week = 0; week < weekCount; week++) ...[
          if (week > 0 && showWeekDividers) const AppDivider(spacing: 0),
          Row(
            children: [
              for (var weekday = 0; weekday < 7; weekday++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: dayAspectRatio,
                    child: _buildDay(
                      context,
                      shown,
                      week * 7 + weekday - leadingBlanks + 1,
                      daysInMonth,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildDay(
    BuildContext context,
    DateTime shown,
    int dayOfMonth,
    int daysInMonth,
  ) {
    if (dayOfMonth < 1 || dayOfMonth > daysInMonth) {
      return const SizedBox.shrink();
    }
    return dayBuilder(context, DateTime(shown.year, shown.month, dayOfMonth));
  }
}
