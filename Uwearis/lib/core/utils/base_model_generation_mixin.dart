import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/points.dart';
import '../../data/profile_data.dart';
import '../../features/widgets/common/overlays/ai_consent_dialog.dart';
import '../../features/widgets/common/overlays/app_dialog.dart';
import '../../features/widgets/common/overlays/confirm_dialog.dart';
import '../../features/widgets/common/overlays/error_dialog.dart';
import '../../l10n/generated/app_localizations.dart';
import '../providers/points_provider.dart';
import '../providers/profile_provider.dart';
import '../services/api_exception.dart';
import '../services/auth_handler.dart';
import '../services/base_service.dart';
import '../services/profile_service.dart';
import 'api_error_text.dart';
import 'debug_log.dart';
import 'image_cache_bust.dart';

typedef GenerateBaseModel =
    Future<GeneratedBaseModel> Function(BaseModelGenerationMode mode);

/// Test seam for the AI render.
final generateBaseModelProvider = Provider<GenerateBaseModel>(
  (ref) =>
      (mode) => ProfileService().generateBaseModel(mode: mode),
);

/// When the free generation opens again, e.g. "Dec 3 01:46".
String baseModelFreeDateLabel(AppLocalizations l10n, DateTime at) =>
    DateFormat.MMMd(l10n.localeName).add_Hm().format(at);

/// Whole days until the free generation opens, rounded up, at least 1.
int baseModelFreeDaysLeft(DateTime at, DateTime now) =>
    math.max(1, (at.difference(now).inMinutes / Duration.minutesPerDay).ceil());

/// "Free generation in 3 days (Dec 3 01:46)", for a generation in cooldown.
String baseModelNextFreeHint(
  AppLocalizations l10n,
  DateTime at,
  DateTime now,
) => l10n.virtualModelNextFreeHint(
  baseModelFreeDaysLeft(at, now),
  baseModelFreeDateLabel(l10n, at),
);

// One base model per user, so no per-entity id.
const _baseModelCacheKey = 'base_model';

/// Bumped by every successful generation: a regenerate can overwrite the
/// same GCS object, and the disk cache would otherwise serve the old render.
/// Prefers the backend's own `base_model_cache_key` (from `ProfileData`)
/// when available; falls back to the local version counter otherwise.
String baseModelImageCacheKey(String? backendKey) => imageCacheKey(
  backendKey,
  '$_baseModelCacheKey-v${ImageCacheBust.versionOf(_baseModelCacheKey)}',
)!;

/// The confirm → render → commit flow behind every "generate virtual model"
/// trigger (My Outfit Profile's preview, the reference photos page's bottom
/// button). A free generation starts a cooldown; during it the user can pay
/// points instead — the backend never switches a free request to points, so
/// the mode is chosen here and the dialog says which one it is.
///
/// [baseModelBusy] is raised before the confirm dialog (the re-entrancy
/// guard — hide/disable triggers on it); [generatingBaseModel] only while the
/// render runs, so the host's `LoadingOverlay` never sits under the dialog.
mixin BaseModelGenerationMixin<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  bool _baseModelBusy = false;
  bool generatingBaseModel = false;

  bool get baseModelBusy => _baseModelBusy;

  /// The trigger's label: free, or the points it costs; [fallback] until
  /// the points cost is known. Call from `build`.
  String baseModelGenerateLabel(
    AppLocalizations l10n,
    ProfileData data, {
    required String fallback,
  }) {
    if (data.isFreeGenerationAvailable(DateTime.now())) {
      return l10n.virtualModelGenerateFreeAction;
    }
    final cost = ref
        .watch(pointsProvider)
        .value
        ?.costOf(PointsAction.baseModel);
    return cost == null
        ? fallback
        : l10n.virtualModelGeneratePointsAction(cost);
  }

  /// Success is silent — the new image is the feedback. Returns whether it
  /// succeeded.
  Future<bool> generateBaseModel() async {
    if (_baseModelBusy) return false;
    setState(() => _baseModelBusy = true);
    try {
      final mode = await _confirmGeneration();
      if (mode == null || !mounted) return false;
      if (!await ensureAiConsent(context) || !mounted) return false;

      setState(() => generatingBaseModel = true);
      final generated = await ref.read(generateBaseModelProvider)(mode);
      if (!mounted) return false;
      ref.read(profileProvider.notifier).setGeneratedBaseModel(generated);
      ImageCacheBust.bump(_baseModelCacheKey);
      return true;
    } on AuthExpiredException {
      if (!mounted) return false;
      await AuthExpiredHandler.handle(context);
      return false;
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
      return false;
    } catch (e) {
      if (!mounted) return false;
      debugLog('generateBaseModel failed: $e');
      if (e is ApiException && e.errorCode == baseModelFreeCooldownErrorCode) {
        // Used up elsewhere (another device): re-read the cooldown so the
        // trigger offers points next time.
        ref.read(profileProvider.notifier).refresh();
      }
      final l10n = AppLocalizations.of(context);
      showErrorDialog(
        context,
        message: apiErrorMessage(
          l10n,
          e,
          fallback: l10n.virtualModelGenerateFailed,
        ),
      );
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _baseModelBusy = false;
          generatingBaseModel = false;
        });
      }
    }
  }

  /// The mode the user agreed to, or null when they backed out (or can't
  /// pay). Throws when the points balance can't be read.
  Future<BaseModelGenerationMode?> _confirmGeneration() async {
    final l10n = AppLocalizations.of(context);
    final data = ref.read(profileProvider).value;
    if (data == null) return null;
    final replaces = data.hasBaseModel;

    if (data.isFreeGenerationAvailable(DateTime.now())) {
      final free = l10n.virtualModelGenerateFreeConfirmBody;
      final ok = await showConfirmDialog(
        context,
        title: l10n.virtualModelGenerateConfirmTitle,
        body: replaces
            ? '${l10n.virtualModelGenerateConfirmBody}\n\n$free'
            : free,
        confirmLabel: l10n.virtualModelGenerateFreeAction,
      );
      return ok ? BaseModelGenerationMode.free : null;
    }

    final points = await ref.read(pointsProvider.future);
    if (!mounted) return null;
    final cost = points.costOf(PointsAction.baseModel);
    if (cost == null) throw StateError('base_model cost missing from /points');
    final nextFree = baseModelFreeDateLabel(
      l10n,
      data.baseModelFreeAvailableAt!,
    );
    if (points.balance < cost) {
      await showDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: l10n.virtualModelGenerateNotEnoughPointsTitle,
          body: l10n.virtualModelGenerateNotEnoughPointsBody(
            cost,
            points.balance,
            nextFree,
          ),
        ),
      );
      return null;
    }
    final ok = await showConfirmDialog(
      context,
      title: l10n.virtualModelGeneratePointsConfirmTitle(cost),
      body: l10n.virtualModelGeneratePointsConfirmBody(
        nextFree,
        cost,
        points.balance,
      ),
      confirmLabel: l10n.virtualModelGeneratePointsAction(cost),
    );
    return ok ? BaseModelGenerationMode.points : null;
  }
}
