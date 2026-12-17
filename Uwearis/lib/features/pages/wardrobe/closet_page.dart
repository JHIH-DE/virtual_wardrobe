import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/sub_category_provider.dart';
import '../../../data/garment.dart';
import '../../../l10n/garment_localization.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/action_disc_button.dart';
import '../../widgets/common/buttons/filter_button.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/common/wardrobe_nav_bar.dart';
import '../../widgets/common/wardrobe_tab_async.dart';
import '../../widgets/garment/category_selector.dart';
import '../../widgets/garment/garment_card.dart';
import '../../widgets/garment/garment_grid.dart';
import '../../widgets/garment/garment_upload_helper.dart';
import 'garment_details_page.dart';
import 'wardrobe_insights_page.dart';

class ClosetPage extends ConsumerStatefulWidget {
  const ClosetPage({super.key});

  @override
  ConsumerState<ClosetPage> createState() => _ClosetPageState();
}

class _ClosetPageState extends ConsumerState<ClosetPage> {
  AppLocalizations get _l10n => AppLocalizations.of(context);

  GarmentCategory _selectedCategory = GarmentCategory.top;
  Set<String> _selectedColors = {'All'};
  Set<String> _selectedProductTypes = {'All'};
  bool _showHidden = false;

  bool get _isFiltered =>
      !_selectedColors.contains('All') ||
      !_selectedProductTypes.contains('All');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final report = wardrobeTabReporter(
        context,
        loadingLabel: _l10n.loadingClosetEllipsis,
        tab: WardrobeTab.closet,
      );
      report(ref.read(garmentsProvider));
      ref.listenManual(garmentsProvider, (_, next) => report(next));
      ref.read(garmentsProvider.notifier).refreshIfNeeded();
    });
  }

  static const _allCategories = [
    GarmentCategory.top,
    GarmentCategory.bottom,
    GarmentCategory.outer,
    GarmentCategory.onePiece,
    GarmentCategory.shoes,
    GarmentCategory.socks,
    GarmentCategory.accessory,
  ];

  List<GarmentCategory> _availableCategories(List<Garment> allGarments) =>
      _allCategories
          .where((c) => allGarments.any((g) => g.category == c))
          .toList();

  GarmentCategory _effectiveCategory(List<GarmentCategory> available) {
    if (available.contains(_selectedCategory)) return _selectedCategory;
    return available.isNotEmpty ? available.first : _selectedCategory;
  }

  List<Garment> _filtered(List<Garment> all, GarmentCategory category) {
    final matching = all.where((g) {
      if (g.category != category) return false;
      final okColor =
          _selectedColors.contains('All') ||
          (g.color != null &&
              _selectedColors.any(
                (c) => c.toLowerCase() == g.color!.toLowerCase(),
              ));
      final okType =
          _selectedProductTypes.contains('All') ||
          _selectedProductTypes.contains(g.subCategory);
      return okColor && okType;
    }).toList();
    if (!_showHidden) return matching;
    return [
      ...matching.where((g) => g.isHidden),
      ...matching.where((g) => !g.isHidden),
    ];
  }

  Widget _buildFilterButton(List<Garment> allGarments) {
    final categoryGarments = allGarments
        .where((g) => g.category == _selectedCategory)
        .toList();
    final availableColors = [
      'All',
      ...GarmentColor.values
          .where(
            (c) => categoryGarments.any(
              (g) =>
                  g.color != null &&
                  g.color!.toLowerCase() == c.label.toLowerCase(),
            ),
          )
          .map((c) => c.label),
    ];
    final typeLabel = readSubCategoryLabel(ref, context);
    final availableTypes = [
      'All',
      ...{
        for (final g in categoryGarments)
          if (g.subCategory.isNotEmpty) g.subCategory,
      }.toList()..sort((a, b) => typeLabel(a).compareTo(typeLabel(b))),
    ];

    final l10n = _l10n;

    return FilterButton(
      isFiltered: _isFiltered,
      groups: [
        FilterGroup.toggleAll(
          label: l10n.color,
          options: availableColors,
          swatchOf: (c) => GarmentColorX.tryParse(c)?.color,
          swatchGradientOf: (c) => GarmentColorX.tryParse(c)?.gradient,
          selected: () => _selectedColors,
          onChanged: (next) => setState(() => _selectedColors = next),
        ),
        FilterGroup.toggleAll(
          label: l10n.productType,
          options: availableTypes,
          labelOf: typeLabel,
          selected: () => _selectedProductTypes,
          onChanged: (next) => setState(() => _selectedProductTypes = next),
        ),
      ],
    );
  }

  /// Garments visible in the grid right now — current category with the
  /// color/product-type filters applied.
  int _currentListCount(List<Garment> all) {
    final available = _availableCategories(all);
    final effectiveCategory = _effectiveCategory(available);
    return _filtered(all, effectiveCategory).length;
  }

  AppToolBar _buildAppBar(AsyncValue<List<Garment>> garmentsAsync) {
    final all = garmentsAsync.value ?? [];
    final available = _availableCategories(all);
    final effectiveCategory = _effectiveCategory(available);
    return AppToolBar(
      title: _l10n.navCloset,
      titleCount: _currentListCount(all),
      centerTitle: false,
      showBackButton: false,
      actions: [
        ActionDiscButton(
          tooltip: _l10n.wardrobeInsights,
          icon: const Icon(
            Icons.bar_chart,
            size: ActionDisc.iconSize,
            color: AppColors.icon,
          ),
          onPressed: () => WardrobeInsightsPage.open(context),
        ),
        ActionDiscButton(
          tooltip: _showHidden
              ? _l10n.hideHiddenGarments
              : _l10n.showHiddenGarments,
          icon: Icon(
            _showHidden ? Icons.visibility : Icons.visibility_off,
            size: ActionDisc.iconSize,
            color: AppColors.icon,
          ),
          onPressed: () => setState(() => _showHidden = !_showHidden),
        ),
        _buildFilterButton(all),
      ],
      bottom: available.isEmpty
          ? null
          : CategorySelector(
              categories: available,
              selectedCategory: effectiveCategory,
              onSelected: (category) => setState(() {
                _selectedCategory = category;
                _selectedColors = {'All'};
                _selectedProductTypes = {'All'};
              }),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // getGarments() includes soft-deleted garments (outfits may reference
    // them); My Closet must exclude them itself.
    final garments = ref.watch(garmentsProvider);
    final active = garments.value?.active ?? const <Garment>[];
    final allHidden =
        !_showHidden && active.isNotEmpty && active.every((g) => g.isHidden);
    final garmentsAsync = garments.whenData(
      (g) => [
        for (final garment in g.active)
          if (_showHidden || !garment.isHidden) garment,
      ],
    );

    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: _buildAppBar(garmentsAsync),
      body: garmentsAsync.wardrobeTabBody(
        data: (all) => _buildBody(all, allHidden: allHidden),
        onRetry: () => ref.read(garmentsProvider.notifier).refresh(),
      ),
    );
  }

  /// [allHidden]: the closet has garments, but Show Hidden Items is off and
  /// every one of them is hidden.
  Widget _buildBody(List<Garment> all, {required bool allHidden}) {
    final available = _availableCategories(all);
    final effectiveCategory = _effectiveCategory(available);
    _scheduleCategoryFix(effectiveCategory);
    return _buildGarmentGridSection(
      all,
      effectiveCategory,
      closetIsEmpty: available.isEmpty,
      allHidden: allHidden,
    );
  }

  /// Syncs `_selectedCategory` after it fell back (e.g. its last garment was
  /// deleted).
  void _scheduleCategoryFix(GarmentCategory effectiveCategory) {
    if (effectiveCategory == _selectedCategory) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _selectedCategory = effectiveCategory);
    });
  }

  Widget _buildGarmentGridSection(
    List<Garment> all,
    GarmentCategory effectiveCategory, {
    required bool closetIsEmpty,
    required bool allHidden,
  }) {
    return RefreshIndicator(
      onRefresh: () => ref.read(garmentsProvider.notifier).refresh(),
      color: AppColors.primary,
      child: _buildGrid(
        _filtered(all, effectiveCategory),
        effectiveCategory,
        closetIsEmpty: closetIsEmpty,
        allHidden: allHidden,
      ),
    );
  }

  Widget _buildGrid(
    List<Garment> garments,
    GarmentCategory category, {
    required bool closetIsEmpty,
    required bool allHidden,
  }) {
    if (garments.isEmpty && allHidden) {
      return EmptyStatePlaceholder(
        icon: Icons.visibility_off_outlined,
        title: _l10n.allGarmentsHidden,
        message: _l10n.allGarmentsHiddenHint,
        actionLabel: _l10n.showHiddenGarments,
        actionIcon: Icons.visibility_outlined,
        onAction: () => setState(() => _showHidden = true),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        fillAvailableSpace: true,
        bottomInset: AppDimens.navBarClearance,
      );
    }
    if (garments.isEmpty) {
      final l10n = _l10n;
      return EmptyStatePlaceholder(
        icon: Icons.inventory_2_outlined,
        title: closetIsEmpty
            ? l10n.noGarmentsInCloset
            : l10n.noGarmentsInCategory(category.localizedLabel(context)),
        message: l10n.closetEmptyCategoryHint,
        actionLabel: l10n.addGarment,
        actionIcon: Icons.add,
        onAction: _addGarment,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        fillAvailableSpace: true,
        bottomInset: AppDimens.navBarClearance,
      );
    }

    return GarmentGrid(
      padding: const EdgeInsets.fromLTRB(
        16,
        AppDimens.cardSpacing,
        16,
        AppDimens.navBarClearance,
      ),
      itemCount: garments.length,
      itemBuilder: (context, index) => _buildGarmentCard(garments[index]),
    );
  }

  void _addGarment() {
    GarmentUploadHelper.showAddClothingDialog(
      context,
      onAdded: (g) => ref.read(garmentsProvider.notifier).addGarment(g),
    );
  }

  Widget _buildGarmentCard(Garment garment) {
    return GarmentCard(
      garment: garment,
      showSelectionIndicator: false,
      onTap: () => _editGarment(garment),
    );
  }

  Future<void> _editGarment(Garment garment) =>
      GarmentDetailsPage.open(context, ref, garment, announceDelete: true);
}
