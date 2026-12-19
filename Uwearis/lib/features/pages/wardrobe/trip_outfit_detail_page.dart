import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/providers/trip_detail_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/outfit_service.dart';
import '../../../core/services/pending_try_on_store.dart';
import '../../../core/services/trip_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/image_cache_bust.dart';
import '../../../core/utils/remaining_points.dart';
import '../../../core/utils/try_on_request.dart';
import '../../../data/garment.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../data/trip_outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../settings/my_outfit_profile_page.dart';
import '../../widgets/common/adaptive_side_layout.dart';
import '../../widgets/common/app_popup_menu.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/pill_button.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/cards/generated_image_card.dart';
import '../../widgets/common/labeled_divider.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/overlays/try_on_dialogs.dart';
import '../../widgets/garment/garment_list_card.dart';
import '../../widgets/outfit/outfit_title.dart';
import '../../widgets/trip/trip_collection_actions.dart';
import 'garment_details_page.dart';
import 'outfit_edit_page.dart';
import 'outfit_group_picker_page.dart';

enum _TripOutfitMenuAction { edit, keep, unkeep, copy, remove }

/// One trip outfit opened from Trip Details' outfit grid: its try-on, missing
/// garments and garments, plus edit / keep / remove / try-on. Renders from
/// [tripDetailProvider], so every change shows on both pages at once.
class TripOutfitDetailPage extends ConsumerStatefulWidget {
  final int tripId;
  final int tripOutfitId;

  /// Opened from Today's Outfit, whose plan may be newer than the cached
  /// collection: a missing outfit is re-read once before it counts as gone.
  final bool reloadIfMissing;

  const TripOutfitDetailPage({
    super.key,
    required this.tripId,
    required this.tripOutfitId,
    this.reloadIfMissing = false,
  });

  @override
  ConsumerState<TripOutfitDetailPage> createState() =>
      _TripOutfitDetailPageState();
}

class _TripOutfitDetailPageState extends ConsumerState<TripOutfitDetailPage>
    with TripCollectionActions {
  bool _renderingOutfit = false;
  bool _copying = false;
  // A try-on whose outcome is unknown, by trip outfit id → its image before
  // the try-on. This endpoint takes no key, so a retry first re-reads the
  // trip, then asks before rendering (and charging) again.
  final Map<int, String> _unknownTryOns = {};
  // The outfit leaving the collection (removed here, or replaced by a
  // Refresh elsewhere) pops this page once.
  bool _popped = false;
  bool _reloadedForMissing = false;
  bool _reloadingForMissing = false;
  Object? _reloadError;

  @override
  int get tripId => widget.tripId;

  @override
  void initState() {
    super.initState();
    ref.listenManual(tripDetailProvider(tripId), (_, next) {
      if (isSettledAuthExpiry(next) && mounted) {
        AuthExpiredHandler.handle(context);
      }
    });
  }

  AppLocalizations get _l10n => AppLocalizations.of(context);

  TripOutfitCollection get _detail =>
      ref.read(tripDetailProvider(tripId)).value ??
      const TripOutfitCollection();

  TripOutfit? _findOutfit(TripOutfitCollection detail) {
    for (final o in detail.outfits) {
      if (o.id == widget.tripOutfitId) return o;
    }
    return null;
  }

  void _popOnce({String? message}) {
    if (_popped || !mounted) return;
    _popped = true;
    if (message != null) {
      showAppSnackBarOn(Overlay.of(context, rootOverlay: true), message);
    }
    Navigator.pop(context);
  }

  /// A first render adds this trip outfit's own image; a re-render replaces
  /// it in place (same outfit id, so its image cache is bumped). The saved
  /// outfit it came from is never re-rendered.
  Future<void> _tryOn(TripOutfit outfit) async {
    if (!await ensureVirtualModelReady(context, ref) || !mounted) return;
    await runCollectionAction(
      fallback: _l10n.failedToGenerateOutfit,
      request: () async {
        final unknownMarker = _unknownTryOns[outfit.id];
        if (unknownMarker != null) {
          final landed = await landedTripTryOn(
            tripId: tripId,
            tripOutfitId: outfit.id,
            beforeMarker: unknownMarker,
          );
          if (landed != null) {
            _unknownTryOns.remove(outfit.id);
            _bumpImage(outfit);
            return landed;
          }
          if (!mounted || !await showRetryWhileUnknownDialog(context)) {
            return null;
          }
          if (!mounted) return null;
        } else if (outfit.hasImage) {
          // A re-render spends a generation on top of the image shown.
          final ok = await showConfirmDialog(
            context,
            title: _l10n.regenerateOutfitConfirmTitle,
            body: _l10n.regenerateOutfitConfirmBody,
            confirmLabel: _l10n.regenerate,
          );
          if (ok != true || !mounted) return null;
        }
        // Read before the await: the page may be gone when it lands.
        final overlay = Overlay.of(context, rootOverlay: true);
        final points = ref.read(pointsProvider.notifier);
        final l10n = _l10n;
        final session = PendingTryOnStore.session;
        setState(() => _renderingOutfit = true);
        try {
          final collection = await sendTripTryOn(
            tripId: tripId,
            before: outfit,
            session: session,
            send: () =>
                TripService().tryOnTripOutfit(tripId, tripOutfitId: outfit.id),
          );
          _unknownTryOns.remove(outfit.id);
          if (PendingTryOnStore.session != session) return null;
          unawaited(announceRemainingPoints(overlay, l10n, points));
          _bumpImage(outfit);
          return collection;
        } on TryOnStillRunning {
          _unknownTryOns[outfit.id] = tripOutfitImageMarker(outfit);
          if (mounted) {
            showErrorDialog(context, message: _l10n.tryOnOutcomeUnknown);
          }
          return null;
        } on SessionChangedException {
          // Unknown, not failed: a retry here first checks whether it landed.
          _unknownTryOns[outfit.id] = tripOutfitImageMarker(outfit);
          rethrow;
        } finally {
          if (mounted) setState(() => _renderingOutfit = false);
        }
      },
    );
  }

  void _bumpImage(TripOutfit outfit) {
    if (outfit.outfitId != null) {
      ImageCacheBust.bump(outfitImageCacheKey(outfit.outfitId!));
    }
  }

  /// Leaves mid-render; the render goes on and is applied if it lands.
  Future<void> _stopWaitingForTryOn() async {
    final stop = await showStopWaitingDialog(context);
    if (!stop || !mounted || !_renderingOutfit) return;
    Navigator.pop(context);
  }

  /// Copies this trip outfit into My Outfits (a new outfit, or a new version
  /// of a picked one). The trip itself doesn't change.
  Future<void> _copyToMyOutfits(TripOutfit outfit) => runCollectionAction(
    fallback: _l10n.tripOutfitCopyFailed,
    request: () async {
      if (outfit.garments.any((g) => g.isDeleted)) {
        showErrorDialog(context, message: _l10n.tripOutfitGarmentsDeleted);
        return null;
      }
      final pick = await Navigator.push<OutfitGroupPick>(
        context,
        MaterialPageRoute(
          builder: (_) => OutfitGroupPickerPage(
            purpose: OutfitGroupPickerPurpose.copyTripOutfit,
            // Not the local "Outfit N" fallback: the backend's own name for
            // an unnamed outfit beats it.
            suggestedName: outfit.name?.trim(),
          ),
        ),
      );
      if (pick == null || !mounted) return null;

      // Read before the await: the page may be gone when it lands.
      final outfits = ref.read(outfitsProvider.notifier);
      final detailNotifier = ref.read(tripDetailProvider(tripId).notifier);
      final overlay = Overlay.of(context, rootOverlay: true);
      final l10n = _l10n;
      final targetGroupId = pick.group?.groupId;
      final service = OutfitService();
      final content = _copyContent(outfit);
      void forgetKey() => service.forgetTripCopyKey(
        tripId,
        tripOutfitId: outfit.id,
        targetGroupId: targetGroupId,
        content: content,
      );
      final key = service.tripCopyKey(
        tripId,
        tripOutfitId: outfit.id,
        targetGroupId: targetGroupId,
        content: content,
      );
      setState(() => _copying = true);
      try {
        final copy = await service.copyTripOutfit(
          tripId,
          tripOutfitId: outfit.id,
          targetGroupId: targetGroupId,
          idempotencyKey: key,
        );
        forgetKey();
        // Only a group this copy just made: a replayed key returns wherever
        // an earlier copy is now, which may be another group of the user's.
        final isNewGroup =
            targetGroupId == null &&
            copy.group.versions.length == 1 &&
            copy.group.versions.single.id == copy.createdOutfitId;
        final group = isNewGroup
            ? await _nameNewGroup(copy.group, pick.newName)
            : copy.group;
        outfits.upsertOutfitGroup(group);
        showAppSnackBarOn(
          overlay,
          l10n.tripOutfitCopiedTo(outfitGroupTitle(l10n, group)),
        );
      } on ApiException catch (e) {
        if (!OutfitService.isRequestRefused(e)) {
          _showCopyOutcomeUnknown(outfits);
          return null;
        }
        forgetKey();
        if (_isTripGone(e)) {
          TripDetailNotifier.announceCollectionChanged(tripId);
          _popOnce(message: l10n.tripNoLongerExists);
          return null;
        }
        if (e.statusCode == 404 && e.errorCode == 'TRIP_OUTFIT_NOT_FOUND') {
          // Removed elsewhere: leave now, whether or not a re-read works;
          // the re-read only catches up the rest of the trip.
          detailNotifier.removeTripOutfit(outfit.id);
          _popOnce(message: l10n.tripOutfitNoLongerInTrip);
          unawaited(_reloadDetailQuietly(detailNotifier));
          return null;
        }
        if (e.errorCode == 'TRIP_OUTFIT_CHANGED_DURING_COPY') {
          // Nothing was created; the next tap copies what the re-read shows.
          unawaited(_reloadDetailQuietly(detailNotifier));
          if (mounted) {
            showErrorDialog(context, message: l10n.tripOutfitChangedDuringCopy);
          }
          return null;
        }
        final message = switch (e.errorCode) {
          outfitGroupVersionLimitErrorCode => l10n.outfitVersionLimitReached(
            OutfitGroup.maxVersions,
          ),
          'OUTFIT_GROUP_NOT_FOUND' ||
          'TARGET_GROUP_NOT_GENERAL' => l10n.copyTargetUnavailable,
          _ => null,
        };
        if (message == null) rethrow;
        // The picker listed it from a stale list.
        unawaited(_refreshOutfitsQuietly(outfits));
        if (mounted) showErrorDialog(context, message: message);
      } on TimeoutException {
        _showCopyOutcomeUnknown(outfits);
      } on http.ClientException {
        _showCopyOutcomeUnknown(outfits);
      } finally {
        if (mounted) setState(() => _copying = false);
      }
      return null;
    },
  );

  /// The backend names a new group after the trip outfit; a different
  /// name picked in the dialog is set afterwards. If that fails the copy
  /// still stands, under the backend's name (which the snack bar shows).
  Future<OutfitGroup> _nameNewGroup(OutfitGroup group, String? name) async {
    if (name == null || name == group.name) return group;
    try {
      await OutfitService().updateGroup(group.groupId, name: name);
      return group.copyWith(name: name);
    } on AuthExpiredException {
      rethrow;
    } on SessionChangedException {
      rethrow;
    } catch (e) {
      debugLog('Failed to name the copied outfit: $e');
      return group;
    }
  }

  /// What the copy would carry: its garments and the image it shows.
  static String _copyContent(TripOutfit outfit) {
    final ids = [for (final g in outfit.garments) ?g.id]..sort();
    return '${ids.join('-')}|${tripOutfitImageMarker(outfit)}';
  }

  String _displayName(TripOutfit outfit, TripOutfitCollection detail) =>
      (outfit.name?.trim().isNotEmpty ?? false)
      ? outfit.name!
      : _l10n.tripOutfitFallbackName(detail.outfits.indexOf(outfit) + 1);

  /// The copy may have landed: the list shows it if so, and the kept key
  /// makes a retry return it rather than copy again.
  void _showCopyOutcomeUnknown(OutfitsNotifier outfits) {
    unawaited(_refreshOutfitsQuietly(outfits));
    if (mounted) {
      showErrorDialog(context, message: _l10n.tripOutfitCopyOutcomeUnknown);
    }
  }

  Future<void> _reloadDetailQuietly(TripDetailNotifier notifier) async {
    try {
      await notifier.reloadTripDetail();
    } catch (e) {
      debugLog('Failed to re-read the trip after a copy: $e');
    }
  }

  Future<void> _refreshOutfitsQuietly(OutfitsNotifier outfits) async {
    try {
      await outfits.refresh();
    } catch (e) {
      debugLog('Failed to refresh outfits after a copy: $e');
    }
  }

  /// Picks from the packed, still-existing garments only.
  Future<void> _edit(TripOutfit outfit) async {
    if (isCollectionActionInFlight) return;
    final suitcase = _detail.suitcase.where((g) => !g.isDeleted).toList();
    final garmentIds = await Navigator.push<Set<int>>(
      context,
      MaterialPageRoute(
        builder: (_) => OutfitEditPage(
          initialGarments: outfit.garments,
          preloadedGarments: suitcase,
          validGarmentIds: {
            for (final g in suitcase)
              if (g.id != null) g.id!,
          },
          title: _l10n.editOutfitTitle,
        ),
      ),
    );
    if (garmentIds == null || !mounted) return;
    await runCollectionAction(
      fallback: _l10n.failedToUpdateDayOutfit,
      request: () => TripService().updateTripOutfit(
        tripId,
        tripOutfitId: outfit.id,
        garmentIds: garmentIds.toList(),
      ),
    );
  }

  Future<void> _togglePin(TripOutfit outfit) => runCollectionAction(
    fallback: _l10n.failedToUpdateDayOutfit,
    request: () => TripService().updateTripOutfit(
      tripId,
      tripOutfitId: outfit.id,
      isPinned: !outfit.isPinned,
    ),
  );

  Future<void> _remove(TripOutfit outfit) async {
    final removed = await runCollectionAction(
      fallback: _l10n.failedToRemoveTripOutfit,
      request: () async {
        final confirmed = await showConfirmDialog(
          context,
          title: _l10n.removeTripOutfitTitle,
          body: _l10n.removeTripOutfitBody,
          confirmLabel: _l10n.remove,
          destructive: true,
        );
        if (confirmed != true) return null;
        return TripService().removeTripOutfit(tripId, tripOutfitId: outfit.id);
      },
    );
    if (removed) _popOnce();
  }

  /// Re-packs only the missing garments that still exist in the closet.
  Future<void> _packMissing(TripOutfit outfit) async {
    final ids = [
      for (final g in outfit.missingGarments(_detail.suitcaseIds))
        if (!g.isDeleted && g.id != null) g.id!,
    ];
    if (ids.isEmpty) return;
    final detailNotifier = ref.read(tripDetailProvider(tripId).notifier);
    await runCollectionAction(
      fallback: _l10n.failedToUpdateSuitcase,
      request: () async {
        final suitcase = await TripService().addSuitcaseItems(
          tripId,
          garmentIds: ids,
        );
        detailNotifier.setSuitcase(suitcase);
        // Saved-outfit candidates depend on the suitcase.
        unawaited(_reloadQuietly(detailNotifier));
        return null;
      },
    );
  }

  /// The trip's garments are its own copies, so a restore or an edit made in
  /// Garment Details re-reads the trip to show it here.
  Future<void> _openGarmentDetail(Garment g) {
    final detailNotifier = ref.read(tripDetailProvider(tripId).notifier);
    return showGarmentDetailDialog(
      context,
      ref,
      g,
      onChanged: (_) => unawaited(_reloadQuietly(detailNotifier)),
    );
  }

  Future<void> _reloadQuietly(TripDetailNotifier notifier) async {
    try {
      await notifier.reloadTripDetail(syncSavedOutfits: true);
    } on AuthExpiredException {
      if (mounted) await AuthExpiredHandler.handle(context);
    } catch (e) {
      debugLog('Failed to reload trip outfits: $e');
    }
  }

  /// Re-fetches the collection for a freshly signed image URL.
  Future<String?> _refreshImageUrl() async {
    try {
      final collection = await TripService().getTripOutfits(tripId);
      return _findOutfit(collection)?.resultImageUrl;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = ref.watch(tripDetailProvider(tripId));
    if (_popped) {
      return const Scaffold(backgroundColor: AppColors.pageBackground);
    }
    // Opened from Today's Outfit, the trip may not be loaded yet.
    if (!collection.hasValue) {
      final error = collection.error;
      if (error != null && !collection.isLoading) {
        if (_isTripGone(error)) return _leaveGoneTrip();
        return _buildStatusScaffold(
          ErrorStateWidget(
            error: error,
            onRetry: () => ref.invalidate(tripDetailProvider(tripId)),
          ),
        );
      }
      return _buildStatusScaffold(const Center(child: AppSpinner()));
    }
    final detail = collection.requireValue;
    final outfit = _findOutfit(detail);
    if (outfit == null) {
      if (widget.reloadIfMissing && !_reloadedForMissing) {
        _reloadedForMissing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _reloadForMissing();
        });
        return _buildStatusScaffold(const Center(child: AppSpinner()));
      }
      final reloadError = _reloadError;
      if (reloadError != null) {
        return _buildStatusScaffold(
          ErrorStateWidget(error: reloadError, onRetry: _reloadForMissing),
        );
      }
      if (_reloadingForMissing) {
        return _buildStatusScaffold(const Center(child: AppSpinner()));
      }
      final message = _reloadedForMissing
          ? _l10n.tripOutfitNoLongerInTrip
          : null;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _popOnce(message: message),
      );
      return const Scaffold(backgroundColor: AppColors.pageBackground);
    }
    final name = _displayName(outfit, detail);
    final missing = outfit.missingGarments(detail.suitcaseIds);
    final missingIds = {for (final g in missing) g.id};
    final canTryOn = missing.isEmpty && outfit.isComplete;
    final locked = isCollectionActionInFlight;

    // A system back mid-render takes the same Stop Waiting confirm.
    return PopScope(
      canPop: !_renderingOutfit,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stopWaitingForTryOn();
      },
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: AppColors.pageBackground,
            appBar: AppToolBar(
              title: name,
              actions: [_buildMenu(outfit, locked)],
            ),
            body: ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                GeneratedImageCard(
                  imageUrl: outfit.resultImageUrl,
                  hasAssignment: true,
                  errorLabel: _l10n.failedToLoadImage,
                  cacheKey: outfit.displayImageCacheKey,
                  onRefreshUrl: _refreshImageUrl,
                  onRegenerate: canTryOn && !locked
                      ? () => _tryOn(outfit)
                      : null,
                  onGenerate: () => _tryOn(outfit),
                  generateLabel: _l10n.generateOutfit,
                  generateEnabled: canTryOn && !locked,
                  generateDisabledMessage: canTryOn
                      ? null
                      : missing.isNotEmpty
                      ? _l10n.tripOutfitMissingGarmentsTryOn
                      : _l10n.tripOutfitIncomplete,
                ),
                if (outfit.reasoning.isNotEmpty) ...[
                  const SizedBox(height: AppDimens.sectionSpacing),
                  for (final line in outfit.reasoning)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        line,
                        style: AppTextStyle.regular14.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                ],
                if (missing.isNotEmpty) ...[
                  const SizedBox(height: AppDimens.sectionSpacing),
                  _MissingGarmentsNotice(
                    missing: missing,
                    onPackMissing: locked ? null : () => _packMissing(outfit),
                    onEdit: locked ? null : () => _edit(outfit),
                  ),
                ],
                const SizedBox(height: AppDimens.sectionSpacing),
                LabeledDivider(
                  label: _l10n.garmentsCount(outfit.garments.length),
                ),
                const SizedBox(height: AppDimens.cardHeaderGap),
                for (final g in outfit.garments)
                  Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppDimens.sectionSpacing,
                    ),
                    child: GarmentListCard(
                      garment: g,
                      isUnavailable: missingIds.contains(g.id),
                      onTap: () => _openGarmentDetail(g),
                    ),
                  ),
              ],
            ),
          ),
          if (_copying)
            Positioned.fill(
              child: LoadingOverlay(label: _l10n.copyingTripOutfitEllipsis),
            ),
          if (_renderingOutfit)
            Positioned.fill(
              child: LoadingOverlay(
                label: _l10n.generatingTryOnEllipsis,
                actionLabel: _l10n.stopWaiting,
                onAction: _stopWaitingForTryOn,
              ),
            ),
        ],
      ),
    );
  }

  /// Whatever ends the session owns the screen, so on auth expiry or a
  /// session change this page keeps its spinner rather than popping.
  Future<void> _reloadForMissing() async {
    setState(() {
      _reloadingForMissing = true;
      _reloadError = null;
    });
    try {
      await ref.read(tripDetailProvider(tripId).notifier).reloadTripDetail();
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
      return;
    } on SessionChangedException {
      return;
    } catch (e) {
      debugLog('TripOutfitDetailPage._reloadForMissing failed: $e');
      if (!mounted) return;
      if (_isTripGone(e)) {
        _leaveGoneTrip();
        return;
      }
      setState(() => _reloadError = e);
    }
    if (mounted) {
      final current = ref.read(tripDetailProvider(tripId)).value;
      // Still gone: Today's plan may be the one pointing here.
      if (current != null && _findOutfit(current) == null) {
        TripDetailNotifier.announceCollectionChanged(tripId);
      }
    }
    if (mounted) setState(() => _reloadingForMissing = false);
  }

  static bool _isTripGone(Object error) =>
      error is ApiException &&
      error.statusCode == 404 &&
      error.errorCode == 'TRIP_NOT_FOUND';

  /// The trip was deleted (e.g. while Today's plan still pointed at it):
  /// a retry can't help, so tell Today and leave.
  Widget _leaveGoneTrip() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_popped || !mounted) return;
      TripDetailNotifier.announceCollectionChanged(tripId);
      _popOnce(message: _l10n.tripNoLongerExists);
    });
    return const Scaffold(backgroundColor: AppColors.pageBackground);
  }

  Widget _buildStatusScaffold(Widget body) => Scaffold(
    backgroundColor: AppColors.pageBackground,
    appBar: const AppToolBar(title: ''),
    body: body,
  );

  Widget _buildMenu(TripOutfit outfit, bool locked) {
    return AppPopupMenu<_TripOutfitMenuAction>(
      variant: AppPopupMenuVariant.toolbar,
      onSelected: (action) => switch (action) {
        _TripOutfitMenuAction.edit => _edit(outfit),
        _TripOutfitMenuAction.keep ||
        _TripOutfitMenuAction.unkeep => _togglePin(outfit),
        _TripOutfitMenuAction.copy => _copyToMyOutfits(outfit),
        _TripOutfitMenuAction.remove => _remove(outfit),
      },
      items: [
        AppPopupMenu.item(
          value: _TripOutfitMenuAction.edit,
          icon: const Icon(
            Icons.edit_outlined,
            size: 20,
            color: AppColors.icon,
          ),
          label: _l10n.editOutfitTitle,
          enabled: !locked,
        ),
        if (outfit.source == TripOutfitSource.suggested)
          AppPopupMenu.item(
            value: outfit.isPinned
                ? _TripOutfitMenuAction.unkeep
                : _TripOutfitMenuAction.keep,
            icon: Icon(
              outfit.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
              size: 20,
              color: AppColors.icon,
            ),
            label: outfit.isPinned ? _l10n.unkeepOutfit : _l10n.keepOutfit,
            enabled: !locked,
          ),
        // An unedited saved outfit is already in My Outfits, unless the
        // trip rendered its own try-on.
        if (outfit.source != TripOutfitSource.savedOutfit ||
            outfit.isManuallyEdited ||
            outfit.sourceOutfitId == null ||
            outfit.outfitId != null)
          AppPopupMenu.item(
            value: _TripOutfitMenuAction.copy,
            icon: const Icon(
              Icons.bookmark_add_outlined,
              size: 20,
              color: AppColors.icon,
            ),
            label: _l10n.copyToMyOutfits,
            enabled: !locked,
          ),
        AppPopupMenu.item(
          value: _TripOutfitMenuAction.remove,
          icon: const Icon(
            Icons.delete_outline,
            size: 20,
            color: AppColors.icon,
          ),
          label: _l10n.removeFromTrip,
          isDestructive: true,
          enabled: !locked,
        ),
      ],
    );
  }
}

class _MissingGarmentsNotice extends StatelessWidget {
  final List<Garment> missing;
  final VoidCallback? onPackMissing;
  final VoidCallback? onEdit;

  const _MissingGarmentsNotice({
    required this.missing,
    this.onPackMissing,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hasDeleted = missing.any((g) => g.isDeleted);
    final canPack = missing.any((g) => !g.isDeleted);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.cardRadius),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: AdaptiveSideLayout(
        sideEdge: AdaptiveSide.trailing,
        gap: 8,
        stackedGap: 4,
        side: TextActionButton(
          TextAction(
            icon: Icons.edit_outlined,
            label: l10n.edit,
            onPressed: onEdit,
          ),
        ),
        content: Row(
          children: [
            const Icon(Icons.error, size: 26, color: AppColors.error),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.missingGarmentsCount(missing.length),
                    style: AppTextStyle.bold16.copyWith(color: AppColors.error),
                  ),
                  if (hasDeleted) ...[
                    const SizedBox(height: 2),
                    Text(
                      l10n.missingGarmentsDeletedHint,
                      style: AppTextStyle.regular13.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (canPack) ...[
                    const SizedBox(height: 8),
                    PillButton(
                      icon: Icons.luggage_outlined,
                      label: l10n.addToSuitcase,
                      onPressed: onPackMissing,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
