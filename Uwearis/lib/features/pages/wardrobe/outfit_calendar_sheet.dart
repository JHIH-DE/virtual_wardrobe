import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/outfit_pins_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/overlays/page_sheet.dart';
import '../../widgets/outfit/outfit_pin_actions.dart';
import '../../widgets/outfit/outfit_pin_calendar.dart';
import '../../widgets/outfit/planned_outfit_dialog.dart';
import 'outfit_details_page.dart';
import 'outfit_picker_page.dart';
import 'outfit_version_picker_page.dart';

Future<void> showOutfitCalendarSheet(BuildContext context) {
  return pageSheet<void>(
    context,
    title: AppLocalizations.of(context).outfitCalendar,
    builder: (_) => const OutfitCalendarSheetContent(),
  );
}

/// Planned outfits from this month up to [dailyOutfitPinMaxDaysAhead] days
/// ahead. Tapping a planned day's outfit previews it, where it can be
/// changed or cleared; an empty day's "+" plans one.
class OutfitCalendarSheetContent extends ConsumerStatefulWidget {
  const OutfitCalendarSheetContent({super.key});

  @override
  ConsumerState<OutfitCalendarSheetContent> createState() =>
      _OutfitCalendarSheetContentState();
}

class _OutfitCalendarSheetContentState
    extends ConsumerState<OutfitCalendarSheetContent> {
  late final DateTime _today = () {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }();
  late final DateTime _lastDay = DateTime(
    _today.year,
    _today.month,
    _today.day + dailyOutfitPinMaxDaysAhead,
  );
  late DateTime _month = _today;

  // Raised before the dialog, the outfit picker or a confirm, so a second
  // tap starts nothing.
  bool _isPinFlowActive = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  bool _canPlan(DateTime day) =>
      !day.isBefore(_today) && !day.isAfter(_lastDay);

  @override
  Widget build(BuildContext context) {
    final provider = outfitPinsProvider(pinMonthOf(_month));
    ref.listen(provider, (_, next) {
      if (isSettledAuthExpiry(next)) AuthExpiredHandler.handle(context);
    });
    final pins = ref.watch(provider);
    return RefreshIndicator(
      onRefresh: () => ref.read(provider.notifier).reloadPins(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          top: 4,
          bottom: MediaQuery.paddingOf(context).bottom,
        ),
        children: [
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
                  firstMonth: _today,
                  lastMonth: _lastDay,
                  pins: pins.value,
                  today: _today,
                  lastSelectable: _lastDay,
                  onDayTap: (day) => _openPlannedDay(day, pins.value),
                  onAddTap: (day) => _runPinFlow(() => _chooseOutfit(day)),
                  enabled: !_isPinFlowActive,
                ),
                if (!pins.hasValue) const AppSpinner(),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _openPlannedDay(
    DateTime day,
    Map<DateTime, DailyOutfitPin>? pins,
  ) => _runPinFlow(() async {
    final pin = pins?[day];
    if (pin == null) return;
    final action = await showPlannedOutfitDialog(
      context,
      pin: pin,
      canChange: _canPlan(day),
    );
    if (!mounted) return;
    switch (action) {
      case PlannedOutfitAction.viewDetails:
        await _openOutfit(pin.outfit);
      case PlannedOutfitAction.change:
        await _chooseOutfit(day);
      case PlannedOutfitAction.remove:
        await unpinOutfitDay(context, ref, day: day);
      case null:
        break;
    }
  });

  /// A pin carries only part of its outfit (no favourite, tags or
  /// temperature), so Outfit Details gets the full version from My Outfits,
  /// re-read once if it isn't listed yet.
  Future<void> _openOutfit(Outfit pinned) async {
    var (version, group) = _listedVersion(pinned);
    if (version == null) {
      final overlay = Overlay.of(context, rootOverlay: true);
      final loading = ModalLoadingOverlay.show(
        context,
        label: _l10n.loadingOutfitsEllipsis,
      );
      try {
        await ref.read(outfitsProvider.notifier).refresh();
      } catch (e) {
        debugLog('Failed to reload outfits for a planned day: $e');
      } finally {
        loading.close();
      }
      if (!mounted) return;
      (version, group) = _listedVersion(pinned);
      if (version == null) {
        showAppSnackBarOn(overlay, _l10n.failedToLoadOutfit);
        return;
      }
    }
    final outfit = version;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OutfitDetailsPage(outfit: outfit, group: group),
      ),
    );
  }

  (Outfit?, OutfitGroup?) _listedVersion(Outfit pinned) {
    final group = groupOf(pinned, ref.read(outfitsProvider).value);
    for (final v in group?.versions ?? const <Outfit>[]) {
      if (v.id == pinned.id) return (v, group);
    }
    return (null, null);
  }

  Future<void> _runPinFlow(Future<void> Function() flow) async {
    if (_isPinFlowActive) return;
    setState(() => _isPinFlowActive = true);
    try {
      await flow();
    } finally {
      if (mounted) setState(() => _isPinFlowActive = false);
    }
  }

  /// The user picked this day on purpose, so a replaced outfit isn't
  /// confirmed again.
  Future<void> _chooseOutfit(DateTime day) async {
    final outfit = await Navigator.push<Outfit>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const OutfitPickerPage(purpose: OutfitPickPurpose.dailyPlan),
      ),
    );
    if (outfit == null || !mounted) return;
    await pinOutfitToDay(
      context,
      ref,
      day: day,
      outfit: outfit,
      confirmReplace: false,
    );
  }
}
