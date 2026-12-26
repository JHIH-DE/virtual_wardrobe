import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    Future<GeneratedBaseModel> Function(
      BaseModelGenerationMode mode,
      String? inputs,
    );

/// Test seam for the AI render.
final generateBaseModelProvider = Provider<GenerateBaseModel>(
  (ref) =>
      (mode, inputs) =>
          ProfileService().generateBaseModel(mode: mode, inputs: inputs),
);

/// Test seam: drops the kept key once its generation is seen to have landed.
final forgetPendingBaseModelProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => ProfileService().forgetPendingBaseModel(),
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
/// button). Only the first generation is free; after that the user pays
/// points — the backend never switches a free request to points, so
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
    if (data.baseModelFreeAvailable) {
      return l10n.virtualModelGenerateFreeAction;
    }
    final cost = ref
        .watch(pointsProvider)
        .value
        ?.costOf(PointsAction.baseModel);
    return cost == null
        ? fallback
        : cost == 0
        ? l10n.virtualModelGenerateFreeAction
        : l10n.virtualModelGeneratePointsAction(cost);
  }

  /// Success is silent — the new image is the feedback. Returns whether it
  /// succeeded.
  Future<bool> generateBaseModel() async {
    if (_baseModelBusy) return false;
    // Nothing to generate from yet: no charge prompt for a request that
    // can't be sent.
    if (ref.read(profileProvider).value == null) return false;
    setState(() => _baseModelBusy = true);
    String? modelBefore;
    try {
      final mode = await _confirmGeneration();
      if (mode == null || !mounted) return false;
      if (!await ensureAiConsent(context) || !mounted) return false;

      final profile = ref.read(profileProvider.notifier);
      var inputs = ref.read(profileProvider).value?.baseModelInputsVersion;
      if (inputs == null) {
        // Unknown after a local edit: re-read it. Still unknown, the service
        // resumes a pending generation rather than starting a new one; an
        // unreadable profile stops here, since that may be an older photo's.
        if (await profile.reloadQuietly() == null) {
          throw Exception('profile re-read failed');
        }
        if (!mounted) return false;
        inputs = ref.read(profileProvider).value?.baseModelInputsVersion;
      }
      setState(() => generatingBaseModel = true);
      modelBefore = ref.read(profileProvider).value?.baseModelCacheKey;
      final generated = await ref.read(generateBaseModelProvider)(mode, inputs);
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
      final code = e is ApiException ? e.errorCode : null;
      if (e is BaseModelOutcomeUnknown) {
        unawaited(_refreshAfterUnknown(modelBefore));
      } else if (code == baseModelFreeUsedErrorCode ||
          code == 'BASE_MODEL_SUPERSEDED' ||
          code == 'BASE_MODEL_REFERENCE_CHANGED') {
        // The model, the photos or the free one may have changed (here or on
        // another device): show what the backend has now.
        unawaited(_reloadProfileQuietly());
      }
      final l10n = AppLocalizations.of(context);
      showErrorDialog(
        context,
        message: switch (code) {
          _ when e is BaseModelOutcomeUnknown =>
            l10n.virtualModelGenerateOutcomeUnknown,
          'BASE_MODEL_SUPERSEDED' => l10n.virtualModelSuperseded,
          'BASE_MODEL_REFERENCE_CHANGED' => l10n.virtualModelReferenceChanged,
          _ => apiErrorMessage(
            l10n,
            e,
            fallback: l10n.virtualModelGenerateFailed,
          ),
        },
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

  /// Shows what the backend has now; a different model there means the
  /// generation landed, so the next one is new rather than its replay.
  /// Without the backend's cache key it can't tell, and the key's age limit
  /// ends it instead.
  Future<void> _refreshAfterUnknown(String? modelBefore) async {
    final forget = ref.read(forgetPendingBaseModelProvider);
    final after = (await _reloadProfileQuietly())?.baseModelCacheKey;
    if (after != null && after != modelBefore) await forget();
  }

  /// Fire-and-forget: an expired session surfaces on the next action.
  Future<ProfileData?> _reloadProfileQuietly() async {
    try {
      return await ref.read(profileProvider.notifier).reloadQuietly();
    } catch (_) {
      return null;
    }
  }

  /// The mode the user agreed to, or null when they backed out (or can't
  /// pay). Throws when the points balance can't be read.
  Future<BaseModelGenerationMode?> _confirmGeneration() async {
    final l10n = AppLocalizations.of(context);
    final data = ref.read(profileProvider).value;
    if (data == null) return null;
    final replaces = data.hasBaseModel;

    if (data.baseModelFreeAvailable) {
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

    final fresh = await ref.read(pointsProvider.notifier).readFreshPoints();
    // Unreadable: rethrow the provider's own error (auth expiry included).
    final PointsSummary points = fresh ?? await ref.read(pointsProvider.future);
    if (!mounted) return null;
    final cost = points.costOf(PointsAction.baseModel);
    if (cost == null) throw StateError('base_model cost missing from /points');
    if (cost == 0) {
      final free = l10n.virtualModelGenerateFreeNowConfirmBody;
      final ok = await showConfirmDialog(
        context,
        title: l10n.virtualModelGenerateConfirmTitle,
        body: replaces
            ? '${l10n.virtualModelGenerateConfirmBody}\n\n$free'
            : free,
        confirmLabel: l10n.virtualModelGenerateFreeAction,
      );
      return ok ? BaseModelGenerationMode.points : null;
    }
    if (points.balance < cost) {
      await showDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: l10n.virtualModelGenerateNotEnoughPointsTitle,
          body: l10n.virtualModelGenerateNotEnoughPointsBody(
            cost,
            points.balance,
          ),
        ),
      );
      return null;
    }
    final ok = await showConfirmDialog(
      context,
      title: l10n.virtualModelGeneratePointsConfirmTitle(cost),
      body: l10n.virtualModelGeneratePointsConfirmBody(cost, points.balance),
      confirmLabel: l10n.virtualModelGeneratePointsAction(cost),
    );
    return ok ? BaseModelGenerationMode.points : null;
  }
}
