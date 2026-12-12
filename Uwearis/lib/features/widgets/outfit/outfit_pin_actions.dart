import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/outfit_pins_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/utils/date_locale.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../data/outfit.dart';
import '../../../data/temperature_fit.dart';
import '../../../l10n/daily_outfit_pin_error_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/overlays/app_snack_bar.dart';
import '../common/overlays/confirm_dialog.dart';
import '../common/overlays/error_dialog.dart';
import '../common/overlays/loading_overlay.dart';

// The pin flows shared by Outfit Details and the Outfit Calendar: an
// optional confirm, a blocking overlay while it saves, then a snack bar or
// an error dialog. Each returns true when the day changed.

String _dayLabel(BuildContext context, DateTime day) =>
    DateFormat.MMMEd(dateLocaleOf(context)).format(day);

/// Pins [outfit] (a version) to [day]. When another outfit holds the day
/// and [confirmReplace], asks first; already this outfit's day does nothing.
Future<bool> pinOutfitToDay(
  BuildContext context,
  WidgetRef ref, {
  required DateTime day,
  required Outfit outfit,
  bool confirmReplace = true,
}) async {
  final l10n = AppLocalizations.of(context);
  final month = outfitPinsProvider(pinMonthOf(day));
  final existing = ref.read(month).value?[day];
  if (existing?.outfit.id == outfit.id) return false;
  final dayLabel = _dayLabel(context, day);
  if (existing != null && confirmReplace) {
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.replacePlannedOutfitTitle,
      body: existing.outfit.groupId == outfit.groupId
          ? l10n.replacePlannedVersionBody(dayLabel)
          : l10n.replacePlannedOutfitBody(
              dayLabel,
              existing.outfit.name ?? l10n.myOutfit,
            ),
      confirmLabel: l10n.replace,
    );
    if (!confirmed || !context.mounted) return false;
  }
  return _sendPinChange(
    context,
    ref.read(month.notifier),
    (pins) => pins.pinOutfit(day, outfit.id),
    messageOf: (change) {
      final first = change.dailyOutfit?.firstOrNull;
      final unsuited =
          first != null &&
          first.isPinned &&
          (first.temperatureFit == TemperatureFit.near ||
              first.temperatureFit == TemperatureFit.outside);
      return unsuited
          ? l10n.plannedForDayTemperatureWarning(dayLabel)
          : l10n.plannedForDay(dayLabel);
    },
  );
}

/// Asks, then removes [day]'s pin.
Future<bool> unpinOutfitDay(
  BuildContext context,
  WidgetRef ref, {
  required DateTime day,
}) async {
  final l10n = AppLocalizations.of(context);
  final dayLabel = _dayLabel(context, day);
  final confirmed = await showConfirmDialog(
    context,
    title: l10n.removeFromPlanTitle,
    body: l10n.removeFromPlanBody(dayLabel),
    confirmLabel: l10n.remove,
  );
  if (!confirmed || !context.mounted) return false;
  return _sendPinChange(
    context,
    ref.read(outfitPinsProvider(pinMonthOf(day)).notifier),
    (pins) => pins.unpinOutfit(day),
    messageOf: (_) => l10n.removedFromDay(dayLabel),
  );
}

Future<bool> _sendPinChange(
  BuildContext context,
  OutfitPinsNotifier pins,
  Future<DailyOutfitPinChange> Function(OutfitPinsNotifier) send, {
  required String Function(DailyOutfitPinChange) messageOf,
}) async {
  final l10n = AppLocalizations.of(context);
  final overlay = Overlay.of(context, rootOverlay: true);
  final loading = ModalLoadingOverlay.show(
    context,
    label: l10n.savingChangesEllipsis,
  );
  try {
    final change = await send(pins);
    loading.close();
    showAppSnackBarOn(overlay, messageOf(change));
    return true;
  } on AuthExpiredException {
    loading.close();
    if (context.mounted) await AuthExpiredHandler.handle(context);
  } on SessionChangedException {
    loading.close();
  } catch (e) {
    loading.close();
    debugLog('pin change failed: $e');
    if (context.mounted) {
      await showErrorDialog(
        context,
        message: dailyOutfitPinErrorMessage(
          l10n,
          e,
          fallback: l10n.failedToUpdatePlan,
        ),
      );
    }
  }
  return false;
}
