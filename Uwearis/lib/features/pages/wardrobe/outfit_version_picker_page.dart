import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/outfit_service.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/garment.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/carousel_dots_indicator.dart';
import '../../widgets/common/labeled_divider.dart';
import '../../widgets/garment/garment_list_card.dart';
import '../../widgets/outfit/outfit_image.dart';
import '../../widgets/outfit/outfit_title.dart';
import 'garment_details_page.dart';

/// What a picked version is for: adding to a trip, or planning a day.
enum OutfitPickPurpose { trip, dailyPlan }

/// Pops with the version on screen, or null. The outfit itself is read-only
/// here (no favourite / regenerate / cover / delete); a garment still opens
/// Garment Details, as everywhere else.
class OutfitVersionPickerPage extends ConsumerStatefulWidget {
  final Outfit outfit;
  final OutfitPickPurpose purpose;

  /// [outfit]'s group when the caller already has it: every version shows
  /// at once instead of after a fetch.
  final OutfitGroup? group;
  final Set<int> packedGarmentIds;

  /// Versions already in the trip can't be added again.
  final Set<int> addedOutfitIds;

  const OutfitVersionPickerPage({
    super.key,
    required this.outfit,
    this.purpose = OutfitPickPurpose.trip,
    this.group,
    this.packedGarmentIds = const {},
    this.addedOutfitIds = const {},
  });

  @override
  ConsumerState<OutfitVersionPickerPage> createState() =>
      _OutfitVersionPickerPageState();
}

class _OutfitVersionPickerPageState
    extends ConsumerState<OutfitVersionPickerPage> {
  // Just the tapped outfit until [_loadVersions] resolves.
  late final List<Outfit> _versions = [widget.outfit];
  int _currentIndex = 0;
  late final PageController _pageController = PageController(
    initialPage: _currentIndex,
  );
  bool _versionsResolved = false;
  String? _groupName;

  // A second tap during the pop transition would pop the page underneath
  // (the outfit grid) too, with this result.
  bool _popped = false;

  Outfit get _current => _versions[_currentIndex];

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    final group = widget.group;
    _groupName = group?.name;
    if (group != null && group.versions.isNotEmpty) {
      final versions = group.versions;
      _versions
        ..clear()
        ..addAll(versions);
      _currentIndex = math.max(
        0,
        versions.indexWhere((o) => o.id == widget.outfit.id),
      );
      _versionsResolved = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(garmentsProvider.notifier).refreshIfNeeded();
      _loadVersions();
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadVersions() async {
    try {
      final group = await OutfitService().getOutfitGroup(widget.outfit.groupId);
      final outfits = group.versions;
      if (!mounted || outfits.isEmpty) return;
      // Order isn't guaranteed; stay on the version showing.
      final matchedIndex = outfits.indexWhere((o) => o.id == _current.id);
      setState(() {
        _groupName = group.name;
        _versions
          ..clear()
          ..addAll(outfits);
        _currentIndex = matchedIndex >= 0 ? matchedIndex : 0;
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentIndex);
      }
    } on AuthExpiredException {
      if (mounted) await AuthExpiredHandler.handle(context);
    } catch (e) {
      // Leave the single seed version showing.
      debugLog('Failed to load outfit versions: $e');
    } finally {
      if (mounted) setState(() => _versionsResolved = true);
    }
  }

  void _pickVersion() {
    if (_popped) return;
    _popped = true;
    Navigator.pop(context, _current);
  }

  @override
  Widget build(BuildContext context) {
    // Only garments still in the closet can be packed.
    final garmentsAsync = ref.watch(garmentsProvider);
    final closetById = {
      for (final g in (garmentsAsync.value ?? const []).active)
        if (g.id != null) g.id!: g,
    };
    final garments = [
      for (final id in _current.garmentIds.toSet())
        if (closetById[id] != null) closetById[id]!,
    ];
    final hasUnpacked = garments.any(
      (g) => !widget.packedGarmentIds.contains(g.id),
    );
    final alreadyAdded = widget.addedOutfitIds.contains(_current.id);
    final hasNotOwned = garments.any((g) => !g.isOwned);
    final isPlan = widget.purpose == OutfitPickPurpose.dailyPlan;
    // The backend refuses to plan an outfit with a deleted garment too.
    final hasDeleted =
        isPlan &&
        garmentsAsync.hasValue &&
        garments.length < _current.garmentIds.toSet().length;
    final isUnfinished = isPlan && _current.status != 'completed';
    final cannotPlan = hasDeleted || isUnfinished;
    final canAdd = !alreadyAdded && !hasNotOwned && !cannotPlan;
    final name = outfitDisplayTitle(
      _l10n,
      groupName: _groupName,
      name: _current.name,
      seasons: _current.seasons,
      style: _current.style,
    );
    final notice = alreadyAdded
        ? _l10n.tripOutfitAlreadyAdded
        : isPlan && (hasNotOwned || hasDeleted)
        ? _l10n.pinErrorGarmentUnavailable
        : isUnfinished
        ? _l10n.pinErrorNotPinnable
        : hasNotOwned
        ? _l10n.tripOutfitHasNotOwned
        : !isPlan && garments.isNotEmpty && !hasUnpacked
        ? _l10n.allItemsAlreadyInSuitcase
        : null;

    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      extendBody: true,
      appBar: AppToolBar(title: name),
      bottomNavigationBar: _buildAddButton(enabled: canAdd),
      body: Builder(
        builder: (bodyContext) => ListView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            canAdd
                ? BottomActionButton.scrollClearance(bodyContext)
                : 24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            _buildVersionCarousel(),
            _buildVersionIndicator(),
            if (notice != null)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: AppDimens.sectionSpacing,
                ),
                child: Text(
                  notice,
                  textAlign: TextAlign.center,
                  style: AppTextStyle.medium14.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            LabeledDivider(label: _l10n.garmentsCount(garments.length)),
            const SizedBox(height: AppDimens.cardHeaderGap),
            for (final g in garments)
              Padding(
                padding: const EdgeInsets.only(
                  bottom: AppDimens.sectionSpacing,
                ),
                child: GarmentListCard(
                  garment: g,
                  // The list reads garmentsProvider, which Garment Details
                  // keeps in sync.
                  onTap: () => showGarmentDetailDialog(
                    context,
                    ref,
                    g,
                    onChanged: (_) {},
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVersionCarousel() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: PageView.builder(
          controller: _pageController,
          onPageChanged: (index) => setState(() => _currentIndex = index),
          itemCount: _versions.length,
          itemBuilder: (_, index) {
            final outfit = _versions[index];
            return OutfitImage(
              imageUrl: outfit.imageUrl,
              groupId: outfit.groupId,
              outfitId: outfit.id,
              cacheKey: outfit.resultImageCacheKey,
              garmentIds: outfit.garmentIds,
              errorLabel: _l10n.failedToLoadImage,
            );
          },
        ),
      ),
    );
  }

  Widget _buildVersionIndicator() {
    if (!_versionsResolved || _versions.length < 2) {
      return const SizedBox(height: AppDimens.sectionSpacing);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: AppDimens.sectionSpacing),
      child: CarouselDotsIndicator(
        count: _versions.length,
        currentIndex: _currentIndex,
      ),
    );
  }

  Widget _buildAddButton({required bool enabled}) {
    return BottomActionButton(
      label: switch (widget.purpose) {
        OutfitPickPurpose.trip => _l10n.addToTrip,
        OutfitPickPurpose.dailyPlan => _l10n.planForThisDay,
      },
      onPressed: enabled ? _pickVersion : null,
    );
  }
}
