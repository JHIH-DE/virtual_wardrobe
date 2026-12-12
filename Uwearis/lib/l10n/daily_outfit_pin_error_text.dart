import '../core/services/api_exception.dart';
import '../core/utils/api_error_text.dart';
import '../data/daily_outfit_pin.dart';
import 'generated/app_localizations.dart';

/// [apiErrorMessage] plus the pin endpoints' own `error_code`s.
String dailyOutfitPinErrorMessage(
  AppLocalizations l10n,
  Object error, {
  required String fallback,
}) {
  if (error is ApiException) {
    final params = error.params;
    final mapped = switch (error.errorCode) {
      DailyOutfitPinErrorCode.notPinnable =>
        params?['reason'] == 'garment_unavailable'
            ? l10n.pinErrorGarmentUnavailable
            : l10n.pinErrorNotPinnable,
      DailyOutfitPinErrorCode.dateInPast => l10n.pinErrorDateInPast,
      DailyOutfitPinErrorCode.dateTooFar => l10n.pinErrorDateTooFar(
        '${(params?['max_days'] as num?)?.toInt() ?? dailyOutfitPinMaxDaysAhead}',
      ),
      _ => null,
    };
    if (mapped != null) return mapped;
  }
  return apiErrorMessage(l10n, error, fallback: fallback);
}
