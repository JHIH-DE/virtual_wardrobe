import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/date_locale.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/images/dashed_add_box.dart';
import '../common/month_calendar.dart';
import 'outfit_image.dart';

/// A month of planned outfits: each pinned day from today on shows its
/// outfit's thumbnail. Past days show only their (grey) number and, like
/// days outside [firstSelectable]..[lastSelectable], can't be tapped;
/// [highlightOutfitId]'s days are marked, and lightly those of another
/// version of [relatedGroupId].
class OutfitPinCalendar extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onMonthChanged;
  final DateTime? firstMonth;
  final DateTime? lastMonth;

  /// The month's pins by day; null while it loads (days show without
  /// thumbnails).
  final Map<DateTime, DailyOutfitPin>? pins;

  final DateTime today;
  final DateTime? firstSelectable;
  final DateTime? lastSelectable;
  final int? highlightOutfitId;
  final int? relatedGroupId;
  final ValueChanged<DateTime> onDayTap;

  /// Set: an empty selectable day shows a "+" box that calls this, and only
  /// the box or a thumbnail ([onDayTap]) can be tapped, not the date.
  final ValueChanged<DateTime>? onAddTap;

  /// False while the caller's own flow runs: the "+" boxes look disabled
  /// and nothing can be tapped.
  final bool enabled;

  const OutfitPinCalendar({
    super.key,
    required this.month,
    required this.onMonthChanged,
    required this.pins,
    required this.today,
    required this.onDayTap,
    this.firstMonth,
    this.lastMonth,
    this.firstSelectable,
    this.lastSelectable,
    this.highlightOutfitId,
    this.relatedGroupId,
    this.onAddTap,
    this.enabled = true,
  });

  bool _isSelectable(DateTime day) =>
      !(firstSelectable != null && day.isBefore(firstSelectable!)) &&
      !(lastSelectable != null && day.isAfter(lastSelectable!));

  @override
  Widget build(BuildContext context) {
    return MonthCalendar(
      month: month,
      onMonthChanged: onMonthChanged,
      firstMonth: firstMonth,
      lastMonth: lastMonth,
      dayAspectRatio: 0.45,
      showWeekDividers: true,
      dayBuilder: (context, day) {
        final isPast = day.isBefore(today);
        final pin = isPast ? null : pins?[day];
        final outfit = pin?.outfit;
        final isHighlighted =
            highlightOutfitId != null && outfit?.id == highlightOutfitId;
        return _PinDayCell(
          day: day,
          pin: pin,
          isToday: day == today,
          isHighlighted: isHighlighted,
          isRelated:
              !isHighlighted &&
              relatedGroupId != null &&
              outfit?.groupId == relatedGroupId,
          isSelectable: !isPast && _isSelectable(day),
          enabled: enabled,
          onTap: () => onDayTap(day),
          addMode: onAddTap != null,
          // No "+" until the month's pins are in: the day may be planned.
          showsAdd: onAddTap != null && pins != null,
          onAdd: () => onAddTap?.call(day),
        );
      },
    );
  }
}

class _PinDayCell extends StatelessWidget {
  final DateTime day;
  final DailyOutfitPin? pin;
  final bool isToday;
  final bool isHighlighted;

  /// Another version of the highlighted outfit.
  final bool isRelated;
  final bool isSelectable;
  final VoidCallback onTap;

  /// See [OutfitPinCalendar.onAddTap]; [showsAdd] is false while pins load.
  final bool addMode;
  final bool showsAdd;
  final VoidCallback onAdd;

  /// See [OutfitPinCalendar.enabled].
  final bool enabled;

  const _PinDayCell({
    required this.day,
    required this.pin,
    required this.isToday,
    required this.isHighlighted,
    required this.isRelated,
    required this.isSelectable,
    required this.onTap,
    required this.addMode,
    required this.showsAdd,
    required this.onAdd,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pin = this.pin;
    final dayLabel = DateFormat.MMMEd(dateLocaleOf(context)).format(day);
    final pinLabel = pin == null
        ? null
        : l10n.outfitPinCalendarDayPlanned(
            dayLabel,
            pin.outfit.name ?? l10n.myOutfit,
          );
    final cell = Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 10),
      child: Column(
        children: [
          const SizedBox(height: 2),
          _buildNumber(),
          const SizedBox(height: 6),
          Expanded(child: _buildContent(l10n, dayLabel, pinLabel)),
        ],
      ),
    );
    if (addMode) {
      return Semantics(label: pin == null ? dayLabel : null, child: cell);
    }
    return Semantics(
      button: isSelectable,
      label: pinLabel ?? dayLabel,
      excludeSemantics: true,
      child: InkWell(
        onTap: isSelectable && enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: cell,
      ),
    );
  }

  Widget _buildNumber() {
    final numberColor = isToday || isHighlighted
        ? AppColors.textOnPrimary
        : isRelated
        ? AppColors.accent
        : isSelectable
        ? AppColors.textPrimary
        : AppColors.hintText;
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isToday
            ? AppColors.textPrimary
            : isHighlighted
            ? AppColors.accent
            : isRelated
            ? AppColors.accentTint
            : null,
      ),
      child: FittedBox(
        child: Text(
          '${day.day}',
          style: (isToday ? AppTextStyle.bold14 : AppTextStyle.regular14)
              .copyWith(color: numberColor),
        ),
      ),
    );
  }

  Widget _buildContent(
    AppLocalizations l10n,
    String dayLabel,
    String? pinLabel,
  ) {
    final pin = this.pin;
    if (pin != null) {
      final thumbnail = Opacity(
        opacity: pin.isUnavailable || !isSelectable ? 0.45 : 1,
        child: _buildThumbnail(pin),
      );
      if (!addMode) return thumbnail;
      return Semantics(
        button: isSelectable,
        enabled: enabled,
        label: pinLabel,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isSelectable && enabled ? onTap : null,
          child: thumbnail,
        ),
      );
    }
    if (!showsAdd || !isSelectable) return const SizedBox.shrink();
    return Semantics(
      button: true,
      enabled: enabled,
      label: l10n.addOutfitForDay(dayLabel),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onAdd : null,
        child: DashedAddBox(enabled: enabled, radius: 6, iconSize: 22),
      ),
    );
  }

  Widget _buildThumbnail(DailyOutfitPin pin) {
    final outfit = pin.outfit;
    return Container(
      width: double.infinity,
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: isHighlighted
            ? Border.all(color: AppColors.accent, width: 1.5)
            : isRelated
            ? Border.all(color: AppColors.accentOutline, width: 1.5)
            : null,
      ),
      child: OutfitImage(
        imageUrl: outfit.imageUrl,
        groupId: outfit.groupId,
        outfitId: outfit.id,
        cacheKey: outfit.resultImageCacheKey,
        garmentIds: outfit.garmentIds,
        alignment: Alignment.topCenter,
        borderRadius: 5,
      ),
    );
  }
}
