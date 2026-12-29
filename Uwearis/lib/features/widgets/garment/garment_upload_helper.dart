import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/points_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/garment_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/garment.dart';
import '../../../data/image_edit_result.dart';
import '../../../data/points.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../pages/wardrobe/garment_details_page.dart';
import '../common/overlays/ai_consent_dialog.dart';
import '../common/overlays/app_dialog.dart';
import '../common/overlays/confirm_dialog.dart';
import '../common/overlays/error_dialog.dart';
import '../common/overlays/feedback_overlay.dart';
import '../common/overlays/loading_overlay.dart';
import '../common/overlays/photo_source_dialog.dart';

/// Where a flat-lay would go: a garment being added (declining keeps the
/// original cut-out), or a saved garment being re-analyzed (creating one
/// replaces its image; declining keeps the current one).
enum FlatLayOfferTarget { newGarment, savedGarment }

class GarmentUploadHelper {
  static void showAddClothingDialog(
    BuildContext context, {
    VoidCallback? onComplete,
    void Function(Garment)? onAdded,
  }) {
    _pickAndStartAddClothingFlow(
      context,
      onComplete: onComplete,
      onAdded: onAdded,
    );
  }

  static Future<void> _pickAndStartAddClothingFlow(
    BuildContext context, {
    VoidCallback? onComplete,
    void Function(Garment)? onAdded,
  }) async {
    final l10n = AppLocalizations.of(context);
    final imagePath = await showPhotoSourceDialog(
      context,
      title: l10n.quickActionAddClothing,
    );
    if (imagePath == null || !context.mounted) return;
    await startAddClothingFlow(
      context,
      imagePath: imagePath,
      onComplete: onComplete,
      onAdded: onAdded,
    );
  }

  /// Shared by camera/album ([showAddClothingDialog]) and photos shared in
  /// from another app (`SharedMediaHandler`).
  static Future<void> startAddClothingFlow(
    BuildContext context, {
    required String imagePath,
    VoidCallback? onComplete,
    void Function(Garment)? onAdded,
  }) async {
    final result = await analyzePhoto(context, imagePath);
    if (result == null || !context.mounted) return;
    await addAnalyzed(context, result, onAdded: onAdded);
    onComplete?.call();
  }

  /// Garment Details' add mode over an analysed photo: the user checks it,
  /// then adds it. [assistantDraftId] when the assistant analysed it.
  static Future<void> addAnalyzed(
    BuildContext context,
    ImageEditResult result, {
    int? assistantDraftId,
    void Function(Garment)? onAdded,
  }) async {
    final newGarment = await Navigator.push<Garment>(
      context,
      MaterialPageRoute(
        builder: (_) => GarmentDetailsPage(
          initialGarment: Garment(
            name: '',
            category: GarmentCategory.top,
            subCategory: '',
            uploadUrl: '',
            objectName: '',
            imageUrl: result.imagePath,
          ),
          initialAnalysisData: result.analysisData,
          analysisToken: result.analysisToken,
          assistantDraftId: assistantDraftId,
        ),
      ),
    );
    if (newGarment != null) {
      onAdded?.call(newGarment);
      if (context.mounted) {
        showFeedbackOverlay(
          context,
          message: AppLocalizations.of(context).clothingAdded,
        );
      }
    }
  }

  /// Background removal + AI metadata, with retry-or-cancel on failure. No
  /// manual crop step: the backend crops to the subject itself. Returns null
  /// on cancel or auth expiry (already handled here).
  static Future<ImageEditResult?> analyzePhoto(
    BuildContext context,
    String imagePath,
  ) async {
    final l10n = AppLocalizations.of(context);
    if (!await ensureAiConsent(context)) return null;
    if (!context.mounted || !await confirmGarmentAnalysis(context)) {
      return null;
    }

    while (true) {
      if (!context.mounted) return null;
      // The request can't be aborted: Cancel (or system back) closes the
      // overlay and this attempt's reply is ignored when it lands.
      var settled = false;
      final cancelled = Completer<AnalyzeGarmentResult?>();
      late final ModalLoadingOverlay loading;
      void cancel() {
        if (settled) return;
        settled = true;
        loading.close();
        cancelled.complete(null);
      }

      // Closes the overlay unless Cancel already did; false once cancelled.
      bool settle() {
        if (settled) return false;
        settled = true;
        loading.close();
        return true;
      }

      loading = ModalLoadingOverlay.show(
        context,
        label: l10n.analyzingGarmentEllipsis,
        actionLabel: l10n.cancel,
        onAction: cancel,
      );
      try {
        final result = await Future.any([
          GarmentService().analyzeGarment(imagePath),
          cancelled.future,
        ]);
        if (result == null || !settle()) return null;
        var resultPath = result.processedImagePath ?? imagePath;
        final flatLayToken = result.flatLayToken;
        if (flatLayToken != null) {
          if (!context.mounted) return null;
          final choice = await offerFlatLay(
            context,
            flatLayToken,
            target: FlatLayOfferTarget.newGarment,
          );
          if (choice == null) return null;
          resultPath = choice.flatLayPath ?? resultPath;
        }
        return ImageEditResult(
          imagePath: resultPath,
          analysisData: result.metadata,
          analysisToken: result.analysisToken,
        );
      } on AuthExpiredException {
        if (!settle()) return null;
        if (context.mounted) await AuthExpiredHandler.handle(context);
        return null;
      } on SessionChangedException {
        // Its session ended meanwhile; whatever ended it owns the UI now.
        settle();
        return null;
      } catch (e) {
        if (!settle()) return null;
        debugLog('GarmentUploadHelper.analyzePhoto: $e');
        if (!context.mounted) return null;
        if (isRetryHopeless(e)) {
          showErrorDialog(
            context,
            message: apiErrorMessage(
              l10n,
              e,
              fallback: l10n.analysisFailedBody,
            ),
          );
          return null;
        }
        final retry = await showConfirmDialog(
          context,
          title: l10n.analysisFailedTitle,
          body: l10n.analysisFailedBody,
          confirmLabel: l10n.retry,
        );
        if (retry != true || !context.mounted) return null;
      }
    }
  }

  /// The balance and prices re-read from the backend: a charge that just
  /// happened (a garment analysis) may not be in [pointsProvider] yet.
  static Future<PointsSummary?> readFreshPoints(BuildContext context) =>
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(pointsProvider.notifier).readFreshPoints();

  /// Before a garment analysis (new photo or re-analysis). Once today's free
  /// analyses are used up it names the cost and balance, or says there
  /// aren't enough points and returns false. While free uses remain (or the
  /// backend doesn't say), it shows [body] as a plain confirm, or nothing
  /// when [body] is null. False when the analysis shouldn't run.
  static Future<bool> confirmGarmentAnalysis(
    BuildContext context, {
    String? title,
    String? body,
    String? confirmLabel,
  }) async {
    final l10n = AppLocalizations.of(context);
    final points = await readFreshPoints(context);
    if (!context.mounted) return false;
    final cost = points?.costOf(PointsAction.garmentAnalysis);
    final charged =
        points != null &&
        cost != null &&
        cost > 0 &&
        points.freeLeftTodayOf(PointsAction.garmentAnalysis) == 0;

    if (!charged) {
      if (body == null) return true;
      return showConfirmDialog(
        context,
        title: title ?? l10n.garmentAnalysisCostTitle,
        body: body,
        confirmLabel:
            confirmLabel ?? MaterialLocalizations.of(context).okButtonLabel,
      );
    }
    final balance = points.balance;
    if (balance < cost) {
      await showDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: title ?? l10n.garmentAnalysisCostTitle,
          body: l10n.garmentAnalysisNotEnoughPointsBody(cost, balance),
        ),
      );
      return false;
    }
    final costLine = l10n.garmentAnalysisCostBody(cost, balance);
    return showConfirmDialog(
      context,
      title: title ?? l10n.garmentAnalysisCostTitle,
      body: body == null ? costLine : '$body\n\n$costLine',
      confirmLabel: l10n.garmentAnalysisAction(cost),
    );
  }

  /// A worn photo the backend kept under [token]: asks whether to spend points
  /// on a flat-lay. Returns the flat-lay's local path (and, for
  /// [FlatLayOfferTarget.savedGarment], the garment with its image replaced),
  /// or a null path to keep the photo as it is; null when the flow should
  /// stop (the screen is gone — the token is discarded — or the session
  /// ended or expired, already handled). For a new garment,
  /// declining or any failure only ends the offer: the token is still the
  /// analysis token `complete` sends, so the original photo is kept either way.
  static Future<({String? flatLayPath, Garment? garment})?> offerFlatLay(
    BuildContext context,
    String token, {
    required FlatLayOfferTarget target,
  }) async {
    final keepsCurrent = target == FlatLayOfferTarget.savedGarment;
    final l10n = AppLocalizations.of(context);
    final points = await readFreshPoints(context);
    if (!context.mounted) {
      discardFlatLayQuietly(token);
      return null;
    }
    final cost = points?.costOf(PointsAction.flatLay);
    final balance = points?.balance;

    if (cost != null && balance != null && balance < cost) {
      await showDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: l10n.flatLayOfferTitle,
          body: keepsCurrent
              ? l10n.flatLayNotEnoughPointsKeepBody(cost, balance)
              : l10n.flatLayNotEnoughPointsBody(cost, balance),
        ),
      );
      discardFlatLayQuietly(token);
      return (flatLayPath: null, garment: null);
    }
    if (!context.mounted) {
      discardFlatLayQuietly(token);
      return null;
    }

    final create = await showDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        title: l10n.flatLayOfferTitle,
        body: cost == 0
            ? l10n.flatLayOfferBodyFree
            : cost != null && balance != null
            ? l10n.flatLayOfferBody(cost, balance)
            : l10n.flatLayOfferBodyNoBalance,
        primaryLabel: cost == 0
            ? l10n.flatLayCreateActionFree
            : cost != null
            ? l10n.flatLayCreateAction(cost)
            : l10n.flatLayCreateActionNoCost,
        onPrimary: () => Navigator.pop(ctx, true),
        secondaryLabel: keepsCurrent
            ? l10n.flatLayKeepCurrentAction
            : l10n.flatLayUseOriginalAction,
        onSecondary: () => Navigator.pop(ctx, false),
      ),
    );
    if (create != true) {
      discardFlatLayQuietly(token);
      return (flatLayPath: null, garment: null);
    }
    if (!context.mounted) {
      discardFlatLayQuietly(token);
      return null;
    }

    final loading = ModalLoadingOverlay.show(
      context,
      label: l10n.creatingFlatLayEllipsis,
    );
    try {
      final result = await GarmentService().generateFlatLay(token);
      loading.close();
      return (flatLayPath: result.path, garment: result.garment);
    } on AuthExpiredException {
      loading.close();
      if (context.mounted) await AuthExpiredHandler.handle(context);
      return null;
    } on SessionChangedException {
      loading.close();
      return null;
    } catch (e) {
      loading.close();
      debugLog('GarmentUploadHelper._offerFlatLay: $e');
      if (context.mounted) {
        await showErrorDialog(
          context,
          message: _flatLayFailureMessage(l10n, e, keepsCurrent: keepsCurrent),
        );
      }
      discardFlatLayQuietly(token);
      return (flatLayPath: null, garment: null);
    }
  }

  static String _flatLayFailureMessage(
    AppLocalizations l10n,
    Object e, {
    required bool keepsCurrent,
  }) {
    final notCreated = keepsCurrent
        ? l10n.flatLayNotCreatedKeep
        : l10n.flatLayNotCreated;
    if (isRetryHopeless(e)) {
      return apiErrorMessage(l10n, e, fallback: notCreated);
    }
    if (e is ApiException && e.errorCode == 'FLAT_LAY_FAILED') {
      return keepsCurrent ? l10n.flatLayFailedKeep : l10n.flatLayFailed;
    }
    return notCreated;
  }

  /// Drops a photo the backend kept for a flat-lay the user won't make.
  static void discardFlatLayQuietly(String token) {
    unawaited(
      GarmentService().discardFlatLay(token).catchError((Object e) {
        debugLog('GarmentUploadHelper.discardFlatLay: $e');
      }),
    );
  }
}
