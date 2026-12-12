import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/outfit_pins_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/images/app_spinner.dart';
import '../common/overlays/error_state_widget.dart';
import '../common/overlays/picker_sheet.dart';
import 'outfit_pin_calendar.dart';

/// Lets the user pick a day for [outfit], from today to
/// [dailyOutfitPinMaxDaysAhead] days ahead; its own days are marked, other
/// planned days show their outfit. Resolves to the tapped day, or null if
/// dismissed. [today] is local midnight. With [hasOtherVersions] the copy
/// speaks of this version, and the group's other versions' days are marked
/// lightly.
Future<DateTime?> showOutfitPinDateSheet(
  BuildContext context, {
  required Outfit outfit,
  required DateTime today,
  bool hasOtherVersions = false,
}) {
  return showPickerSheet<DateTime>(
    context,
    fitContent: true,
    builder: (_) => _OutfitPinDateSheet(
      outfit: outfit,
      today: today,
      hasOtherVersions: hasOtherVersions,
    ),
  );
}

class _OutfitPinDateSheet extends ConsumerStatefulWidget {
  final Outfit outfit;
  final DateTime today;
  final bool hasOtherVersions;

  const _OutfitPinDateSheet({
    required this.outfit,
    required this.today,
    required this.hasOtherVersions,
  });

  @override
  ConsumerState<_OutfitPinDateSheet> createState() =>
      _OutfitPinDateSheetState();
}

class _OutfitPinDateSheetState extends ConsumerState<_OutfitPinDateSheet> {
  late final DateTime _lastDay = DateTime(
    widget.today.year,
    widget.today.month,
    widget.today.day + dailyOutfitPinMaxDaysAhead,
  );

  // Opens on the month of the outfit's next planned day.
  late DateTime _month = () {
    final dates = widget.outfit.pinnedDates ?? const <DateTime>[];
    final next = dates.where((d) => !d.isBefore(widget.today));
    return next.isEmpty ? widget.today : next.first;
  }();

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  Widget build(BuildContext context) {
    final provider = outfitPinsProvider(pinMonthOf(_month));
    ref.listen(provider, (_, next) {
      if (isSettledAuthExpiry(next)) AuthExpiredHandler.handle(context);
    });
    final pins = ref.watch(provider);
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PickerSheetHeader(
            _l10n.wearOnADay,
            description: widget.hasOtherVersions
                ? _l10n.wearOnADayVersionDescription
                : _l10n.wearOnADayDescription,
          ),
          if (pins.hasError && !pins.hasValue)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppDimens.sectionSpacing,
              ),
              child: ErrorStateWidget(
                error: pins.error!,
                onRetry: () => ref.invalidate(provider),
              ),
            )
          else
            Stack(
              alignment: Alignment.center,
              children: [
                OutfitPinCalendar(
                  month: _month,
                  onMonthChanged: (month) => setState(() => _month = month),
                  firstMonth: widget.today,
                  lastMonth: _lastDay,
                  pins: pins.value,
                  today: widget.today,
                  firstSelectable: widget.today,
                  lastSelectable: _lastDay,
                  highlightOutfitId: widget.outfit.id,
                  relatedGroupId: widget.hasOtherVersions
                      ? widget.outfit.groupId
                      : null,
                  // The caller decides by the day's current pin, so wait
                  // for the month to load.
                  onDayTap: (day) {
                    if (pins.hasValue) Navigator.pop(context, day);
                  },
                ),
                if (!pins.hasValue) const AppSpinner(),
              ],
            ),
        ],
      ),
    );
  }
}
