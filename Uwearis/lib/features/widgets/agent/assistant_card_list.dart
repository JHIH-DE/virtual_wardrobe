import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../data/assistant.dart';
import '../../../data/garment.dart';
import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../common/buttons/pill_button.dart';
import '../common/buttons/text_action_bar.dart';
import '../garment/garment_card.dart';
import '../outfit/outfit_card.dart';
import 'assistant_action_card.dart';
import 'assistant_garment_draft_tile.dart';
import 'assistant_reply_layout.dart';

/// The cards under an assistant reply, in order: garments and outfits as
/// the app's own cards (the closet's copy when loaded, so tags and images
/// match the rest of the app), navigation as buttons, proposed actions as
/// [AssistantActionCard] followed by what they produced. Garments that make
/// an outfit have their own Create Outfit, so the backend's button for exactly
/// those is skipped, as is a navigation [canNavigate] refuses.
class AssistantCardList extends ConsumerWidget {
  final List<AssistantCard> cards;
  final ValueChanged<int> onGarmentTap;
  final ValueChanged<Outfit> onOutfitTap;

  /// Null: a card has no long press.
  final ValueChanged<Garment>? onGarmentLongPress;
  final ValueChanged<Outfit>? onOutfitLongPress;
  final ValueChanged<AssistantNavigateCard> onNavigate;
  final bool Function(AssistantNavigateCard card) canNavigate;
  final bool Function(AssistantAction action) isActionBusy;
  final String? Function(AssistantAction action) actionErrorText;
  final ValueChanged<AssistantAction> onConfirmAction;
  final ValueChanged<AssistantAction> onCancelAction;
  final ValueChanged<AssistantGarmentDraft> onReviewDraft;

  const AssistantCardList({
    super.key,
    required this.cards,
    required this.onGarmentTap,
    required this.onOutfitTap,
    this.onGarmentLongPress,
    this.onOutfitLongPress,
    required this.onNavigate,
    required this.canNavigate,
    required this.isActionBusy,
    required this.actionErrorText,
    required this.onConfirmAction,
    required this.onCancelAction,
    required this.onReviewDraft,
  });

  static const double _outfitCardWidth = 160;

  /// Room for the cards' shadows inside their horizontal lists.
  static const double _shadowRoom = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = _joinRows([
      for (final card in cards)
        if (card is AssistantGarmentsCard ||
            card is AssistantOutfitsCard ||
            card is AssistantPendingActionCard ||
            card is AssistantGarmentDraftCard ||
            (card is AssistantNavigateCard && canNavigate(card)))
          card,
    ]);
    final wearable = [
      for (final row in rows)
        if (row is AssistantGarmentsCard && isAssistantWearable(row))
          {for (final g in row.garments) g.id},
    ];
    final shown = [
      for (final row in rows)
        if (!(row is AssistantNavigateCard &&
            row.screen == AssistantScreen.createOutfit &&
            wearable.any((ids) => setEquals(ids, row.garmentIds.toSet()))))
          row,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, card) in shown.indexed) ...[
          if (i > 0) const SizedBox(height: AppDimens.cardSpacing),
          switch (card) {
            AssistantGarmentsCard() when isAssistantWearable(card) => Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildGarments(ref, card),
                _buildCreateOutfit(l10n, card),
              ],
            ),
            AssistantGarmentsCard() => _buildGarments(ref, card),
            AssistantOutfitsCard() => _buildOutfits(ref, card),
            AssistantNavigateCard() => PillButton(
              icon: LucideIcons400.arrowRight,
              label: card.label ?? assistantScreenLabel(l10n, card.screen),
              onPressed: () => onNavigate(card),
            ),
            AssistantPendingActionCard() => _buildAction(card),
            AssistantGarmentDraftCard(:final draft) =>
              AssistantGarmentDraftTile(
                draft: draft,
                onReview: () => onReviewDraft(draft),
                onOpenGarment: onGarmentTap,
              ),
          },
        ],
      ],
    );
  }

  /// The assistant may send each garment or outfit as a card of its own:
  /// neighbours of one kind share a row, each item once. Garments sent
  /// together are a combination and keep a row of their own.
  static List<AssistantCard> _joinRows(List<AssistantCard> cards) {
    final joined = <AssistantCard>[];
    AssistantCard? previous;
    for (final card in cards) {
      final last = joined.lastOrNull;
      final afterCombination =
          previous != null && isAssistantCombination(previous);
      previous = card;
      if (last is AssistantGarmentsCard &&
          card is AssistantGarmentsCard &&
          !afterCombination &&
          !isAssistantCombination(card)) {
        final ids = {for (final g in last.garments) g.id};
        joined.last = AssistantGarmentsCard([
          ...last.garments,
          ...card.garments.where((g) => ids.add(g.id)),
        ]);
      } else if (last is AssistantOutfitsCard && card is AssistantOutfitsCard) {
        final ids = {for (final o in last.outfits) o.id};
        joined.last = AssistantOutfitsCard([
          ...last.outfits,
          ...card.outfits.where((o) => ids.add(o.id)),
        ]);
      } else {
        joined.add(card);
      }
    }
    return joined;
  }

  Widget _buildAction(AssistantPendingActionCard card) {
    final action = card.action;
    final results = action.status == AssistantActionStatus.succeeded
        ? card.resultCards
              .where((c) => c is! AssistantPendingActionCard)
              .toList()
        : const <AssistantCard>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AssistantActionCard(
          key: ValueKey('assistantAction${action.id}'),
          action: action,
          busy: isActionBusy(action),
          errorText: actionErrorText(action),
          onConfirm: () => onConfirmAction(action),
          onCancel: () => onCancelAction(action),
        ),
        if (results.isNotEmpty) ...[
          const SizedBox(height: AppDimens.cardSpacing),
          AssistantCardList(
            cards: results,
            onGarmentTap: onGarmentTap,
            onOutfitTap: onOutfitTap,
            onGarmentLongPress: onGarmentLongPress,
            onOutfitLongPress: onOutfitLongPress,
            onNavigate: onNavigate,
            canNavigate: canNavigate,
            isActionBusy: isActionBusy,
            actionErrorText: actionErrorText,
            onConfirmAction: onConfirmAction,
            onCancelAction: onCancelAction,
            onReviewDraft: onReviewDraft,
          ),
        ],
      ],
    );
  }

  Widget _buildGarments(WidgetRef ref, AssistantGarmentsCard card) {
    final closet = {
      for (final g in ref.watch(garmentsProvider).value ?? const <Garment>[])
        if (g.id != null) g.id!: g,
    };
    final garments = [
      for (final g in card.garments) closet[g.id] ?? _garmentOf(g),
    ];
    return _horizontal(
      height: AppDimens.garmentCardHeight,
      itemWidth: AppDimens.garmentCardWidth,
      count: garments.length,
      onLongPress: _onItem(onGarmentLongPress, garments),
      itemBuilder: (i) => GarmentCard(
        garment: garments[i],
        showSelectionIndicator: false,
        onTap: () => onGarmentTap(garments[i].id!),
      ),
    );
  }

  Widget _buildCreateOutfit(AppLocalizations l10n, AssistantGarmentsCard card) {
    return Transform.translate(
      offset: const Offset(TextActionButton.labelPadding, 0),
      child: TextActionButton(
        TextAction(
          icon: LucideIcons400.plus,
          label: l10n.createOutfit,
          onPressed: () => onNavigate(
            AssistantNavigateCard(
              screen: AssistantScreen.createOutfit,
              garmentIds: [for (final g in card.garments) g.id],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutfits(WidgetRef ref, AssistantOutfitsCard card) {
    final saved = {
      for (final group in ref.watch(outfitsProvider).value ?? const [])
        for (final version in group.versions) version.id: version,
    };
    final outfits = <Outfit>[
      for (final o in card.outfits) saved[o.id] ?? _outfitOf(o),
    ];
    return _horizontal(
      height: AppDimens.outfitCardHeight,
      itemWidth: _outfitCardWidth,
      count: outfits.length,
      onLongPress: _onItem(onOutfitLongPress, outfits),
      itemBuilder: (i) =>
          OutfitCard(outfit: outfits[i], onTap: () => onOutfitTap(outfits[i])),
    );
  }

  static ValueChanged<int>? _onItem<T>(
    ValueChanged<T>? action,
    List<T> items,
  ) => action == null ? null : (i) => action(items[i]);

  Widget _horizontal({
    required double height,
    required double itemWidth,
    required int count,
    required ValueChanged<int>? onLongPress,
    required Widget Function(int i) itemBuilder,
  }) {
    return SizedBox(
      height: height + _shadowRoom * 2,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.symmetric(vertical: _shadowRoom),
        itemCount: count,
        separatorBuilder: (_, _) =>
            const SizedBox(width: AppDimens.cardSpacing),
        itemBuilder: (context, i) => GestureDetector(
          onLongPress: onLongPress == null
              ? null
              : Feedback.wrapForLongPress(() => onLongPress(i), context),
          child: SizedBox(width: itemWidth, child: itemBuilder(i)),
        ),
      ),
    );
  }

  /// A card for a garment the closet hasn't loaded (or no longer has).
  static Garment _garmentOf(AssistantGarment g) => Garment(
    id: g.id,
    name: g.name ?? '',
    category: GarmentCategoryX.fromApiValue(g.category),
    subCategory: '',
    uploadUrl: '',
    objectName: '',
    color: g.color,
    imageUrl: g.image?.url,
    imageCacheKey: g.image?.cacheKey,
  );

  static Outfit _outfitOf(AssistantOutfit o) => Outfit(
    id: o.id,
    groupId: o.groupId,
    name: o.name,
    garmentIds: o.garmentIds,
    imageUrl: o.image?.url ?? '',
    resultImageCacheKey: o.image?.cacheKey,
  );
}

/// The App's own text for a navigation button the backend left unlabelled.
String assistantScreenLabel(AppLocalizations l10n, AssistantScreen screen) {
  return switch (screen) {
    AssistantScreen.closet => l10n.assistantOpenCloset,
    AssistantScreen.garmentDetail => l10n.assistantOpenGarment,
    AssistantScreen.addGarment => l10n.assistantOpenAddGarment,
    AssistantScreen.outfits => l10n.assistantOpenOutfits,
    AssistantScreen.outfitDetail => l10n.assistantOpenOutfit,
    AssistantScreen.createOutfit => l10n.assistantOpenCreateOutfit,
    AssistantScreen.dailyOutfit => l10n.assistantOpenDailyOutfit,
    AssistantScreen.trips => l10n.assistantOpenTrips,
    AssistantScreen.tripDetail => l10n.assistantOpenTrip,
    AssistantScreen.matchLook => l10n.assistantOpenMatchLook,
    AssistantScreen.wardrobeInsights => l10n.assistantOpenWardrobeInsights,
    AssistantScreen.points => l10n.assistantOpenPoints,
    AssistantScreen.profile => l10n.assistantOpenProfile,
  };
}
