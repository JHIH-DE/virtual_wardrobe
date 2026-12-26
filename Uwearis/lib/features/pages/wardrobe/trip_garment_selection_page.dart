import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/providers/trip_suggestion_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/auth_storage.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/trip_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/try_on_request.dart' show mayStillBeRunning;
import '../../../data/garment.dart';
import '../../../data/packing_analysis.dart';
import '../../../data/points.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../core/providers/sub_category_provider.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/garment_color_type_filter.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/expandable_insight_body.dart';
import '../../widgets/common/buttons/pill_button.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/garment/category_selector.dart';
import '../../widgets/garment/garment_card.dart';
import '../../widgets/garment/garment_grid.dart';

class TripGarmentSelectionPage extends ConsumerStatefulWidget {
  final int tripId;
  final List<Garment> garments;
  final Set<int> initiallySelectedIds;

  const TripGarmentSelectionPage({
    super.key,
    required this.tripId,
    required this.garments,
    required this.initiallySelectedIds,
  });

  @override
  ConsumerState<TripGarmentSelectionPage> createState() =>
      _TripGarmentSelectionPageState();
}

class _TripGarmentSelectionPageState
    extends ConsumerState<TripGarmentSelectionPage> {
  static const _categories = [
    GarmentCategory.top,
    GarmentCategory.bottom,
    GarmentCategory.outer,
    GarmentCategory.onePiece,
    GarmentCategory.shoes,
    GarmentCategory.socks,
    GarmentCategory.accessory,
  ];

  late final Set<int> _selectedIds = {...widget.initiallySelectedIds};
  late final List<GarmentCategory> _availableCategories = _categories
      .where((c) => widget.garments.any((g) => g.category == c))
      .toList();
  late GarmentCategory _selectedCategory = _availableCategories.isEmpty
      ? GarmentCategory.top
      : _availableCategories.first;
  final Map<GarmentCategory, PackingCategory> _adviceByCategory = {};
  bool _loadingAdvice = true;
  bool _reasoningExpanded = false;

  /// No analysis is stored (never paid for, or cleared by an itinerary edit),
  /// so the tips card offers one.
  bool _analysisMissing = false;

  /// Charged AI call: raised before the first await (see CLAUDE.md).
  bool _isAnalyzing = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  final _filter = GarmentColorTypeFilter();

  /// [TripSuitcasePage] stages the diff and confirms it.
  void _returnSelection() => Navigator.pop(context, _selectedIds);

  @override
  void initState() {
    super.initState();
    _loadAdvice();
  }

  Future<void> _loadAdvice() async {
    try {
      // Cached; Trip Details already fetched it.
      final analysis = await ref.read(
        tripSuggestionProvider(widget.tripId).future,
      );
      _applyAnalysis(analysis);
    } on AuthExpiredException {
      if (mounted) await AuthExpiredHandler.handle(context);
      return;
    } catch (e) {
      debugLog('Failed to load packing advice: $e');
    } finally {
      if (mounted) setState(() => _loadingAdvice = false);
    }
  }

  void _applyAnalysis(PackingAnalysis? analysis) {
    _analysisMissing = analysis == null;
    _adviceByCategory
      ..clear()
      ..addEntries(
        (analysis?.categories ?? const <PackingCategory>[]).map(
          (c) => MapEntry(c.category, c),
        ),
      );
  }

  /// Asks before spending points, then runs and stores the analysis.
  Future<void> _runAnalysis() async {
    if (_isAnalyzing) return;
    final session = AuthStorage.sessionEpoch;
    setState(() => _isAnalyzing = true);
    try {
      if (!await ensureAiConsent(context) || !mounted) return;
      if (!await _confirmAnalysis() || !mounted) return;
      // Charged: never send it under the next account.
      if (AuthStorage.sessionEpoch != session) return;
      // The overlay closes on system back while this keeps running, so the
      // page may be gone when the charged reply lands; the cache must still
      // learn about it, or the paid offer would come back.
      final container = ProviderScope.containerOf(context, listen: false);
      final suggestion = tripSuggestionProvider(widget.tripId);
      final loading = ModalLoadingOverlay.show(
        context,
        label: _l10n.analyzingTripEllipsis,
      );
      try {
        final analysis = await TripService().analyzeTrip(widget.tripId);
        loading.close();
        container.invalidate(suggestion);
        if (!mounted) return;
        setState(() => _applyAnalysis(analysis));
      } on AuthExpiredException {
        loading.close();
        if (mounted) await AuthExpiredHandler.handle(context);
      } on SessionChangedException {
        loading.close();
      } on PackingAnalysisCleared {
        loading.close();
        container.invalidate(suggestion);
        if (!mounted) return;
        showErrorDialog(context, message: _l10n.packingAnalysisCleared);
      } catch (e) {
        debugLog('TripGarmentSelectionPage._runAnalysis failed: $e');
        if (!mayStillBeRunning(e) && e is! TripAiOutcomeUnknown) {
          loading.close();
          if (!mounted) return;
          showErrorDialog(
            context,
            message:
                e is ApiException &&
                    e.errorCode == 'TRIP_CHANGED_DURING_PACKING'
                ? _l10n.packingAnalysisTripChanged
                : apiErrorMessage(
                    _l10n,
                    e,
                    // Only a server error comes after the charge (refunded);
                    // anything else was refused before it.
                    fallback: e is ApiException && e.statusCode >= 500
                        ? _l10n.packingAnalysisFailed
                        : _l10n.packingAnalysisUnavailable,
                  ),
          );
          return;
        }
        // No reply: it may have finished and been charged. Read the stored
        // one before saying anything, and never promise a refund.
        container.invalidate(suggestion);
        PackingAnalysis? landed;
        try {
          landed = await container.read(suggestion.future);
        } catch (readError) {
          debugLog('TripGarmentSelectionPage re-read failed: $readError');
        }
        loading.close();
        // It landed: the next analysis is a new one, not this replay.
        if (landed != null) {
          unawaited(TripService().forgetLandedPackingAnalysis(widget.tripId));
        }
        if (!mounted) return;
        if (landed != null) {
          setState(() => _applyAnalysis(landed));
          return;
        }
        showErrorDialog(context, message: _l10n.packingAnalysisOutcomeUnknown);
      }
    } finally {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  /// The cost and balance re-read from `/points`; without them, still asks.
  Future<bool> _confirmAnalysis() async {
    final points = await ref.read(pointsProvider.notifier).readFreshPoints();
    if (!mounted) return false;
    final cost = points?.costOf(PointsAction.tripPacking);
    final balance = points?.balance;
    if (cost == 0) {
      return showConfirmDialog(
        context,
        title: _l10n.packingAnalysisConfirmTitle,
        body: _l10n.packingAnalysisConfirmBodyFree,
        confirmLabel: _l10n.packingAnalysisConfirmActionFree,
      );
    }
    if (cost != null && balance != null && balance < cost) {
      await showDialog<void>(
        context: context,
        builder: (_) => AppDialog(
          title: _l10n.packingAnalysisConfirmTitle,
          body: _l10n.packingAnalysisNotEnoughPointsBody(cost, balance),
        ),
      );
      return false;
    }
    return showConfirmDialog(
      context,
      title: _l10n.packingAnalysisConfirmTitle,
      body: cost != null && balance != null
          ? _l10n.packingAnalysisConfirmBody(cost, balance)
          : _l10n.packingAnalysisConfirmBodyNoBalance,
      confirmLabel: cost != null
          ? _l10n.packingAnalysisConfirmAction(cost)
          : _l10n.packingAnalysisConfirmActionNoCost,
    );
  }

  void _toggle(Garment garment) {
    final id = garment.id;
    if (id == null) return;
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  List<Garment> get _byCategory =>
      widget.garments.where((g) => g.category == _selectedCategory).toList();

  AppToolBar _buildAppBar() {
    final l10n = _l10n;
    return AppToolBar(
      title: l10n.selectGarmentsTitle,
      onBack: _returnSelection,
      actions: [
        _filter.buildButton(
          l10n,
          _byCategory,
          onChanged: () => setState(() {}),
          typeLabelOf: readSubCategoryLabel(ref, context),
        ),
      ],
      bottom: _buildCategorySelector(),
    );
  }

  /// Selected-on-entry first, then AI-suggested, then the rest. Uses
  /// [TripGarmentSelectionPage.initiallySelectedIds], not the live selection,
  /// so a toggled item doesn't jump under the user's finger.
  List<Garment> _sortedItemsForCategory(PackingCategory? advice) {
    final items = _filter.apply(_byCategory);
    final suggested = advice?.suggestedGarmentIds ?? const <int>{};
    final selectedBucket = <Garment>[];
    final suggestedBucket = <Garment>[];
    final restBucket = <Garment>[];
    for (final g in items) {
      if (widget.initiallySelectedIds.contains(g.id)) {
        selectedBucket.add(g);
      } else if (suggested.contains(g.id)) {
        suggestedBucket.add(g);
      } else {
        restBucket.add(g);
      }
    }
    return [...selectedBucket, ...suggestedBucket, ...restBucket];
  }

  @override
  Widget build(BuildContext context) {
    final advice = _adviceByCategory[_selectedCategory];
    final items = _sortedItemsForCategory(advice);
    final selectedInCategory = _byCategory
        .where((g) => _selectedIds.contains(g.id))
        .length;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _returnSelection();
      },
      child: Scaffold(
        backgroundColor: AppColors.pageBackground,
        appBar: _buildAppBar(),
        body: CustomScrollView(
          slivers: [
            if (_loadingAdvice || advice != null || _analysisMissing)
              SliverToBoxAdapter(
                child: _buildSelectionTipsCard(advice, selectedInCategory),
              ),
            _buildGridSliver(items, advice),
          ],
        ),
      ),
    );
  }

  CategorySelector _buildCategorySelector() {
    return CategorySelector(
      categories: _availableCategories,
      selectedCategory: _selectedCategory,
      onSelected: (category) => setState(() {
        _selectedCategory = category;
        _filter.reset();
        _reasoningExpanded = false;
      }),
    );
  }

  Widget _buildGridSliver(List<Garment> items, PackingCategory? advice) {
    if (items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyStatePlaceholder(
          message: AppLocalizations.of(
            context,
          ).noGarmentsInCategory(_selectedCategory.localizedLabel(context)),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverGrid(
        gridDelegate: GarmentGrid.gridDelegate,
        delegate: SliverChildBuilderDelegate(
          (context, i) => _buildGarmentGridItem(items[i], advice),
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _buildGarmentGridItem(Garment g, PackingCategory? advice) {
    final selected = _selectedIds.contains(g.id);
    final suggested = advice?.suggestedGarmentIds.contains(g.id) ?? false;
    return Stack(
      children: [
        GarmentCard(garment: g, isSelected: selected, onTap: () => _toggle(g)),
        if (suggested) _buildSuggestedBadge(advice),
      ],
    );
  }

  Widget _buildSuggestedBadge(PackingCategory? advice) {
    return Positioned(
      top: 8,
      left: 8,
      child: GestureDetector(
        onTap: () =>
            showAppSnackBar(context, advice?.reasoning ?? _l10n.suggestedByAi),
        child: const Icon(Icons.auto_awesome, size: 18, color: AppColors.icon),
      ),
    );
  }

  Widget _buildSelectionTipsCard(
    PackingCategory? advice,
    int selectedInCategory,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AppCardShell(
        title: _l10n.selectionTips,
        child: _loadingAdvice
            ? Text(
                _l10n.loadingPackingSuggestions,
                style: AppTextStyle.insightCardBody,
              )
            : _analysisMissing
            ? _buildAnalysisOffer()
            : _buildAdviceContent(advice!, selectedInCategory),
      ),
    );
  }

  Widget _buildAnalysisOffer() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _l10n.packingAnalysisOfferHint,
          style: AppTextStyle.insightCardBody,
        ),
        const SizedBox(height: 12),
        PillButton(
          icon: Icons.auto_awesome,
          label: _l10n.packingAnalysisGetAction,
          enabled: !_isAnalyzing,
          onPressed: _runAnalysis,
        ),
      ],
    );
  }

  Widget _buildAdviceContent(PackingCategory advice, int selectedInCategory) {
    return ExpandableInsightBody(
      title: Text(
        _l10n.recommendedSelectedCount(
          advice.recommendedQuantity,
          selectedInCategory,
        ),
        style: AppTextStyle.insightCardBody,
      ),
      detail: advice.reasoning,
      showToggle: advice.reasoning.isNotEmpty,
      expanded: _reasoningExpanded,
      onToggle: () => setState(() => _reasoningExpanded = !_reasoningExpanded),
    );
  }
}
