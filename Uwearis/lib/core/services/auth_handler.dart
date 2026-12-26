import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pages/common/login_page.dart';
import '../../features/widgets/common/overlays/app_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/agent_status_provider.dart';
import '../providers/assistant_chat_provider.dart';
import '../providers/magazine_provider.dart';
import '../providers/adjustment_options_provider.dart';
import '../providers/backgrounds_provider.dart';
import '../providers/sub_category_provider.dart';
import '../providers/daily_outfit_provider.dart';
import '../providers/garment_outfits_provider.dart';
import '../providers/garments_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/outfit_pins_provider.dart';
import '../providers/outfits_provider.dart';
import '../providers/points_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/style_profile_provider.dart';
import '../providers/style_taste_provider.dart';
import '../providers/trip_detail_provider.dart';
import '../providers/trip_suggestion_provider.dart';
import '../providers/trips_provider.dart';
import '../providers/unstyled_garments_provider.dart';
import '../providers/wardrobe_insights_provider.dart';
import '../providers/weather_provider.dart';
import '../utils/analytics.dart';
import '../utils/crash_handler.dart';
import '../utils/daily_points_notice.dart';
import '../utils/original_photo_cache.dart';
import 'auth_storage.dart';
import 'garment_service.dart';
import '../utils/generate_try_on_preference.dart';
import 'outfit_service.dart';
import 'pending_try_on_store.dart';
import 'points_service.dart';

class AuthExpiredException implements Exception {
  final String _message;
  AuthExpiredException([this._message = 'Authentication expired']);
  @override
  String toString() => _message;
}

/// The test every auth-expiry listener on a provider uses. A value that is
/// still loading may carry the previous build's error — after a sign-in, the
/// previous account's — so only a settled one counts.
bool isSettledAuthExpiry(AsyncValue<Object?> value) =>
    !value.isLoading && value.error is AuthExpiredException;

/// Call wherever a session ends. Does not touch Riverpod providers — see
/// [invalidateSignedInProviders].
Future<void> clearSignedInSession() async {
  await AuthStorage.clear();
  await GlobalErrorHandler.setReportingUser(null);
  await Analytics.setUser(null);
  await GarmentService().clearClosetAnalysisCache();
  GarmentService().clearGarmentCache();
  await OriginalPhotoCache.clear();
  OutfitService().clearGroupCache();
  OutfitService().clearPendingTripCopyKeys();
  await PendingTryOnStore.clear();
  await DailyPointsNotice.clear();
  await GenerateTryOnPreference.clear();
  await WeatherNotifier.clearCache();
  PointsService.forgetSession();
  LocaleNotifier.forgetBackendLocale();
}

/// Providers outlive the Navigator, so without this a new sign-in would see
/// the previous account's data. Call on successful login, NOT at logout:
/// the old WardrobeShell's tabs still watch these providers until its route is
/// disposed (~300ms after `pushAndRemoveUntil`), and invalidating then makes
/// them refetch with no token and raise a spurious "Session Expired" dialog.
void invalidateSignedInProviders(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  container.invalidate(profileProvider);
  container.invalidate(adjustmentOptionsProvider);
  container.invalidate(backgroundsProvider);
  container.invalidate(subCategoryCatalogProvider);
  container.invalidate(pointsProvider);
  container.invalidate(garmentsProvider);
  container.invalidate(garmentOutfitsProvider);
  container.invalidate(outfitsProvider);
  container.invalidate(tripsProvider);
  container.invalidate(tripDetailProvider);
  container.invalidate(tripSuggestionProvider);
  container.invalidate(dailyOutfitProvider);
  container.invalidate(outfitPinsProvider);
  container.invalidate(styleProfileProvider);
  container.invalidate(styleTasteProfileProvider);
  container.invalidate(weatherProvider);
  container.invalidate(wardrobeInsightsProvider);
  container.invalidate(unstyledGarmentsProvider);
  container.invalidate(magazineHomeProvider);
  container.invalidate(magazineStoryProvider);
  // Before the chat, so the old status doesn't read its reset as news.
  container.invalidate(agentStatusProvider);
  container.invalidate(assistantChatProvider);
}

class AuthExpiredHandler {
  // Several mounted tabs can each report the same expired session.
  static bool _isHandling = false;

  static Future<void> handle(BuildContext context) async {
    if (_isHandling) return;
    _isHandling = true;
    try {
      await clearSignedInSession();

      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context);
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AppDialog(
          title: l10n.sessionExpiredTitle,
          body: l10n.sessionExpiredMessage,
        ),
      );

      if (!context.mounted) return;

      // Providers are invalidated on the next login, not here.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    } finally {
      _isHandling = false;
    }
  }
}
