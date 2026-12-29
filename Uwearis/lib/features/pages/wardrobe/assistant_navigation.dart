import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/wardrobe_shell.dart';
import '../../../core/providers/assistant_chat_provider.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/providers/trips_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/assistant_service.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/garment_service.dart';
import '../../../core/services/outfit_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/assistant.dart';
import '../../../data/image_edit_result.dart';
import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/wardrobe_nav_bar.dart';
import '../../widgets/garment/garment_upload_helper.dart';
import '../settings/my_outfit_profile_page.dart';
import '../settings/points_page.dart';
import 'garment_details_page.dart';
import 'outfit_details_page.dart';
import 'today_outfit_page.dart';
import 'trip_details_page.dart';
import 'wardrobe_insights_page.dart';

/// Whether the App can open what [card] points at. Only today's daily
/// outfit has a page; a wardrobe tab needs the shell ([canSelectTab]).
bool canOpenAssistantScreen(
  AssistantNavigateCard card, {
  required bool canSelectTab,
  DateTime? now,
}) {
  return switch (card.screen) {
    AssistantScreen.dailyOutfit => card.date == _dayKey(now ?? DateTime.now()),
    AssistantScreen.closet ||
    AssistantScreen.outfits ||
    AssistantScreen.trips => canSelectTab,
    _ => true,
  };
}

String _dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Opens what an assistant navigate card points at. A wardrobe tab closes
/// the assistant and switches the shell to it through [onSelectTab]. Details
/// opened here hand Ask Uwearis back through [onAskAssistant].
Future<void> openAssistantScreen(
  BuildContext context,
  WidgetRef ref,
  AssistantNavigateCard card, {
  ValueChanged<WardrobeTab>? onSelectTab,
  ValueChanged<AssistantAttachment>? onAskAssistant,
}) async {
  switch (card.screen) {
    case AssistantScreen.closet:
      _selectTab(context, WardrobeTab.closet, onSelectTab);
    case AssistantScreen.outfits:
      _selectTab(context, WardrobeTab.outfits, onSelectTab);
    case AssistantScreen.trips:
      _selectTab(context, WardrobeTab.tripPlanner, onSelectTab);
    case AssistantScreen.garmentDetail:
      await openAssistantGarment(
        context,
        ref,
        card.garmentId!,
        onAskAssistant: onAskAssistant,
      );
    case AssistantScreen.addGarment:
      GarmentUploadHelper.showAddClothingDialog(
        context,
        onAdded: (g) => ref.read(garmentsProvider.notifier).addGarment(g),
      );
    case AssistantScreen.outfitDetail:
      await openAssistantOutfit(
        context,
        ref,
        outfitId: card.outfitId!,
        groupId: card.groupId!,
        onAskAssistant: onAskAssistant,
      );
    case AssistantScreen.createOutfit:
      await openAddOutfit(context, ref, initialGarmentIds: card.garmentIds);
    case AssistantScreen.dailyOutfit:
      await _push(context, const TodayOutfitPage());
    case AssistantScreen.tripDetail:
      await _openTrip(context, ref, card.tripId!);
    case AssistantScreen.matchLook:
      await openAddOutfit(context, ref, startMatchALook: true);
    case AssistantScreen.wardrobeInsights:
      await WardrobeInsightsPage.open(context);
    case AssistantScreen.points:
      await _push(context, const PointsPage());
    case AssistantScreen.profile:
      await _push(context, const MyOutfitProfilePage());
  }
}

/// Garment Details for a garment the assistant showed: the closet's copy,
/// or one read by id.
Future<void> openAssistantGarment(
  BuildContext context,
  WidgetRef ref,
  int garmentId, {
  ValueChanged<AssistantAttachment>? onAskAssistant,
}) {
  return GarmentDetailsPage.openById(
    context,
    ref,
    garmentId,
    onAskAssistant: onAskAssistant,
    onUnavailable: () => showAppSnackBar(
      context,
      AppLocalizations.of(context).wardrobeGarmentUnavailable,
    ),
  );
}

/// Garment Details' add mode for a photo the assistant analysed, offering a
/// flat-lay first where one is possible. [onChanged] gets the draft's new
/// state: added, or found added or expired meanwhile.
Future<void> openAssistantGarmentDraft(
  BuildContext context,
  WidgetRef ref,
  AssistantGarmentDraft draft, {
  required ValueChanged<AssistantGarmentDraft> onChanged,
}) async {
  final l10n = AppLocalizations.of(context);
  AssistantGarmentDraft withStatus(
    AssistantGarmentDraftStatus status, {
    int? garmentId,
  }) => AssistantGarmentDraft(
    id: draft.id,
    status: status,
    name: draft.name,
    category: draft.category,
    image: draft.image,
    garmentId: garmentId,
  );

  final AssistantGarmentDraftDetail detail;
  var imagePath = '';
  final loading = ModalLoadingOverlay.show(
    context,
    label: l10n.loadingAppEllipsis,
  );
  try {
    detail = await ref
        .read(assistantChatProvider.notifier)
        .readGarmentDraft(draft.id);
    final imageUrl = detail.draft.image?.url;
    if (detail.draft.status == AssistantGarmentDraftStatus.ready) {
      if (imageUrl == null) throw Exception('garment draft without an image');
      imagePath = await GarmentService().downloadProcessedImage(imageUrl);
    }
    loading.close();
  } on AuthExpiredException {
    loading.close();
    if (context.mounted) await AuthExpiredHandler.handle(context);
    return;
  } on SessionChangedException {
    loading.close();
    return;
  } catch (e) {
    loading.close();
    debugLog('openAssistantGarmentDraft: load failed (${e.runtimeType})');
    if (!context.mounted) return;
    final gone =
        e is ApiException &&
        (e.errorCode == AssistantService.garmentDraftExpired ||
            e.errorCode == AssistantService.garmentDraftNotFound);
    if (gone) onChanged(withStatus(AssistantGarmentDraftStatus.expired));
    showAppSnackBar(
      context,
      gone
          ? l10n.assistantDraftExpired
          : apiErrorMessage(l10n, e, fallback: l10n.failedToLoad),
    );
    return;
  }
  if (!context.mounted) return;
  if (detail.draft.status != AssistantGarmentDraftStatus.ready) {
    onChanged(detail.draft);
    // Its Add to Closet got through although the reply was lost, so the
    // loaded closet doesn't have it.
    if (detail.draft.status == AssistantGarmentDraftStatus.added &&
        ref.exists(garmentsProvider)) {
      unawaited(ref.read(garmentsProvider.notifier).refresh());
    }
    showAppSnackBar(
      context,
      detail.draft.status == AssistantGarmentDraftStatus.added
          ? l10n.assistantDraftAdded
          : l10n.assistantDraftExpired,
    );
    return;
  }

  final flatLayToken = detail.flatLayToken;
  if (flatLayToken != null && await ensureAiConsent(context)) {
    if (!context.mounted) return;
    final choice = await GarmentUploadHelper.offerFlatLay(
      context,
      flatLayToken,
      target: FlatLayOfferTarget.newGarment,
    );
    if (choice == null) return;
    imagePath = choice.flatLayPath ?? imagePath;
  }
  if (!context.mounted) return;
  // Taken now: the assistant may be gone by the time it is added.
  final garments = ref.read(garmentsProvider.notifier);
  await GarmentUploadHelper.addAnalyzed(
    context,
    ImageEditResult(
      imagePath: imagePath,
      analysisData: detail.metadata,
      analysisToken: detail.analysisToken,
    ),
    assistantDraftId: draft.id,
    onAdded: (g) {
      garments.addGarment(g);
      onChanged(withStatus(AssistantGarmentDraftStatus.added, garmentId: g.id));
    },
  );
}

/// Outfit Details for an outfit the assistant showed: the saved copy and
/// its group when Outfits has them, otherwise the group read from the
/// backend. A deleted outfit says so.
Future<void> openAssistantOutfit(
  BuildContext context,
  WidgetRef ref, {
  required int outfitId,
  required int groupId,
  ValueChanged<AssistantAttachment>? onAskAssistant,
}) async {
  final l10n = AppLocalizations.of(context);
  final groups = ref.read(outfitsProvider).value;
  // By version: it may have moved to another outfit since [groupId].
  var group = groupWithOutfit(groups, outfitId);
  var outfit = group?.versions.where((v) => v.id == outfitId).firstOrNull;
  if (outfit == null) {
    final loading = ModalLoadingOverlay.show(
      context,
      label: l10n.loadingAppEllipsis,
    );
    try {
      group = await OutfitService().getOutfitGroup(groupId);
      outfit = group.versions.where((v) => v.id == outfitId).firstOrNull;
      loading.close();
    } on AuthExpiredException {
      loading.close();
      if (context.mounted) await AuthExpiredHandler.handle(context);
      return;
    } on SessionChangedException {
      loading.close();
      return;
    } catch (e) {
      loading.close();
      debugLog('openAssistantOutfit: load failed (${e.runtimeType})');
      if (!context.mounted) return;
      showAppSnackBar(
        context,
        e is ApiException && e.statusCode == 404
            ? l10n.assistantOutfitUnavailable
            : apiErrorMessage(l10n, e, fallback: l10n.failedToLoad),
      );
      return;
    }
  }
  if (!context.mounted) return;
  if (outfit == null) {
    showAppSnackBar(context, l10n.assistantOutfitUnavailable);
    return;
  }
  await _push(
    context,
    OutfitDetailsPage(
      outfit: outfit,
      group: group,
      onAskAssistant: onAskAssistant,
    ),
  );
}

/// [openAssistantOutfit] for an outfit card's outfit.
Future<void> openAssistantOutfitCard(
  BuildContext context,
  WidgetRef ref,
  Outfit outfit, {
  ValueChanged<AssistantAttachment>? onAskAssistant,
}) => openAssistantOutfit(
  context,
  ref,
  outfitId: outfit.id,
  groupId: outfit.groupId,
  onAskAssistant: onAskAssistant,
);

Future<void> _openTrip(BuildContext context, WidgetRef ref, int tripId) async {
  final l10n = AppLocalizations.of(context);
  try {
    final trips = await ref.read(tripsProvider.future);
    if (!context.mounted) return;
    final trip = trips.where((t) => t.id == '$tripId').firstOrNull;
    if (trip == null) {
      showAppSnackBar(context, l10n.tripNoLongerExists);
      return;
    }
    await _push(context, TripDetailsPage(trip: trip));
  } on AuthExpiredException {
    if (context.mounted) await AuthExpiredHandler.handle(context);
  } on SessionChangedException {
    return;
  } catch (e) {
    debugLog('openAssistantScreen: trips failed (${e.runtimeType})');
    if (!context.mounted) return;
    showAppSnackBar(
      context,
      apiErrorMessage(l10n, e, fallback: l10n.failedToLoad),
    );
  }
}

/// Closes the assistant (and anything over it) back to the shell, then
/// shows [tab].
void _selectTab(
  BuildContext context,
  WardrobeTab tab,
  ValueChanged<WardrobeTab>? onSelectTab,
) {
  if (onSelectTab == null) return;
  Navigator.of(context).popUntil((route) => route.isFirst);
  onSelectTab(tab);
}

Future<void> _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
