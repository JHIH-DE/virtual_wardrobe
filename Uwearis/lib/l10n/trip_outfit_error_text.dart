import '../core/services/api_exception.dart';
import '../core/services/trip_service.dart';
import '../core/utils/api_error_text.dart';
import 'generated/app_localizations.dart';

/// [apiErrorMessage] plus the Trip Outfit Collection's own `error_code`s,
/// shared by Trip Details and the Suitcase page.
String tripOutfitErrorMessage(
  AppLocalizations l10n,
  Object error, {
  required String fallback,
}) {
  if (error is TripAiOutcomeUnknown) {
    return l10n.tripOutfitGenerateOutcomeUnknown;
  }
  if (error is ApiException) {
    final mapped = switch (error.errorCode) {
      'TRIP_OUTFIT_ALREADY_ADDED' => l10n.tripOutfitAlreadyAdded,
      'TRIP_OUTFIT_DUPLICATE' => l10n.tripOutfitDuplicate,
      'TRIP_OUTFIT_INCOMPLETE' => l10n.tripOutfitIncomplete,
      'TRIP_OUTFIT_GARMENT_NOT_IN_SUITCASE' => l10n.tripOutfitGarmentNotPacked,
      'TRIP_OUTFIT_GARMENTS_MISSING' => l10n.tripOutfitMissingGarmentsTryOn,
      'TRIP_OUTFIT_GARMENTS_DELETED' => l10n.tripOutfitGarmentsDeleted,
      'TRIP_OUTFIT_TRY_ON_IN_PROGRESS' => l10n.tripOutfitTryOnInProgress,
      'TRIP_AI_RATE_LIMITED' => l10n.tripAiRateLimited,
      'TRIP_OUTFIT_GENERATION_IN_PROGRESS' =>
        l10n.tripOutfitGenerationInProgress,
      'TRIP_CHANGED_DURING_OUTFIT_GENERATION' =>
        l10n.tripChangedDuringOutfitGeneration,
      'SAVED_OUTFIT_UNAVAILABLE' => l10n.savedOutfitUnavailable,
      'SAVED_OUTFIT_NOT_OWNED' => l10n.tripOutfitHasNotOwned,
      'GARMENT_NOT_OWNED' => l10n.notOwnedCannotBePacked,
      _ => null,
    };
    if (mapped != null) return mapped;
  }
  return apiErrorMessage(l10n, error, fallback: fallback);
}
