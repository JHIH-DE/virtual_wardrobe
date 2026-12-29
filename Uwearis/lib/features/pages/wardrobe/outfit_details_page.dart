import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/providers/backgrounds_provider.dart';
import '../../../core/providers/daily_outfit_provider.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/outfit_pins_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/services/outfit_service.dart';
import '../../../core/services/pending_try_on_store.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/idempotency_key.dart';
import '../../../core/utils/image_cache_bust.dart';
import '../../../core/utils/outfit_garments.dart';
import '../../../core/utils/remaining_points.dart';
import '../../../core/utils/try_on_request.dart';
import '../../../data/assistant.dart';
import '../../../data/daily_outfit_pin.dart';
import '../../../data/garment.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../settings/my_outfit_profile_page.dart';
import '../../widgets/common/app_popup_menu.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/pill_button.dart';
import '../../widgets/common/cards/category_tag.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/cards/card_corner_badge.dart';
import '../../widgets/common/carousel_dots_indicator.dart';
import '../../widgets/common/images/fullscreen_image_viewer.dart';
import '../../widgets/common/images/refreshable_network_image.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/feedback_overlay.dart';
import '../../widgets/common/overlays/loading_overlay.dart';
import '../../widgets/common/overlays/save_changes_dialog.dart';
import '../../widgets/common/overlays/text_input_dialog.dart';
import '../../widgets/common/overlays/try_on_dialogs.dart';
import 'garment_details_page.dart';
import 'outfit_group_picker_page.dart';
import '../../widgets/outfit/outfit_garment_collage.dart';
import '../../widgets/outfit/outfit_garment_section.dart';
import '../../widgets/outfit/try_on_confirm_dialog.dart';
import '../../widgets/outfit/outfit_image.dart';
import '../../widgets/outfit/outfit_pin_actions.dart';
import '../../widgets/outfit/outfit_pin_date_sheet.dart';
import '../../widgets/outfit/outfit_share_sheet.dart';
import '../../widgets/outfit/outfit_tag_row.dart';
import '../../widgets/outfit/outfit_tags_sheet.dart';
import '../../widgets/outfit/outfit_title.dart';
import 'assistant_page.dart';
import 'create_outfit_page.dart';

enum _OutfitMenuAction { rename, askAssistant, share, delete }

enum _VersionMenuAction { wearOnDay, setCover, move, tryOn, delete }

class OutfitDetailsPage extends ConsumerStatefulWidget {
  final Outfit outfit;

  /// [outfit]'s group when the caller already has it (the Outfits list):
  /// every version shows at once instead of after a fetch.
  final OutfitGroup? group;

  /// Set when opened from a filtered Outfits list (with [group]): only the
  /// versions it accepts show, until Disable Filter.
  final bool Function(Outfit version)? versionFilter;

  /// Freshly rendered from Add Outfit: shows a "Save" action, and leaving
  /// before saving prompts (Don't Save deletes the whole group).
  final bool isNew;

  /// False for entry points (e.g. Trip Details) that shouldn't offer
  /// "+ New Version".
  final bool showEditOutfitWhenSaved;

  /// As `GarmentDetailsPage.onAskAssistant`, with the version shown.
  final ValueChanged<AssistantAttachment>? onAskAssistant;

  const OutfitDetailsPage({
    super.key,
    required this.outfit,
    this.group,
    this.versionFilter,
    this.isNew = false,
    this.showEditOutfitWhenSaved = true,
    this.onAskAssistant,
  });

  @override
  ConsumerState<OutfitDetailsPage> createState() => _OutfitDetailsPageState();
}

class _OutfitDetailsPageState extends ConsumerState<OutfitDetailsPage> {
  bool _isDeleting = false;
  // Discarding a new outfit (deleting its group) on leave.
  bool _isLeaving = false;
  // Hides the Save button until _fetchOutfitDetails resolves, so it doesn't
  // flash on entry points that hide it.
  bool _isResolvingSavedStatus = false;
  List<Garment>? _garments;
  bool _isLoadingGarments = false;
  // Lets [_loadGarments] skip re-fetching the set it already has.
  Set<int>? _loadedGarmentIds;
  // Only the latest [_loadGarments] may apply: a swipe/animation loads every
  // page it passes, and those loads can land out of order.
  int _garmentsRequest = 0;
  // The id set the latest in-flight load is fetching; only read while
  // [_isLoadingGarments].
  Set<int>? _loadingGarmentIds;
  // The latest load failed; [_garments] is cleared so another version's
  // set isn't shown under this photo.
  Object? _garmentsError;
  // Guards against re-entering _openCreateAnotherVersion.
  bool _isAddingVersion = false;
  // [isNew] only: Save was tapped, so leaving no longer prompts.
  bool _saved = false;
  bool _isRegenerating = false;
  // Held from the tap until the flow ends, so a tap during its confirm or
  // consent check (before [_isRegenerating] is set) opens no second confirm.
  bool _isRegenerateFlowActive = false;
  // The last regenerate's key while its outcome is unknown: retrying the same
  // outfit reuses it, so a backend that honours keys replays instead of
  // rendering again.
  String? _regenerateKey;
  int? _regenerateKeyOutfitId;
  // The background [_regenerateKey] was sent with: a replay of that key must
  // send the same body.
  int? _regenerateBackgroundId;
  bool _regenerateStatusUnavailable = false;
  bool _isSettingCover = false;
  // Held from the tap through the target picker and the request.
  bool _isMoveFlowActive = false;
  // Only while the move request is in flight: drives its overlay.
  bool _isMoving = false;
  // Keeps the tag button disabled so two tag saves can't race.
  bool _isSavingTags = false;

  // The tag save's optimistic version while it's in flight; a pin change
  // replaces it with its own copy, which stays this save's.
  Outfit? _optimisticTags;
  // Schedule: raised before the date sheet, so a second tap opens no
  // second sheet or confirm.
  bool _isPinFlowActive = false;
  StreamSubscription<DailyOutfitPinChange>? _pinChanges;

  // Seeded with widget.outfit, replaced by [_loadGroupOutfits].
  late final List<Outfit> _versions = [widget.outfit];

  int _currentIndex = 0;
  late final PageController _pageController = PageController(
    initialPage: _currentIndex,
  );

  // False until [_loadGroupOutfits] resolves, so the counter / version-only
  // menu items don't pop in after a single-version first render.
  bool _versionsResolved = false;

  /// Ids of the versions in the carousel when [OutfitDetailsPage.
  /// versionFilter] hides some; null shows all. Versions added here join it,
  /// and an edited version stays until the page closes.
  Set<int>? _shownIds;

  /// The carousel's versions; [_currentIndex] indexes this. Version limits,
  /// cover and delete still go by the whole group in [_versions].
  List<Outfit> get _shown => _shownIds == null
      ? _versions
      : [
          for (final v in _versions)
            if (_shownIds!.contains(v.id)) v,
        ];

  /// The version shown in the carousel; photo, garments and the version
  /// actions apply to it.
  Outfit get _current => _shown[_currentIndex];

  /// [_current]'s position in [_versions].
  int get _currentVersionIndex =>
      _versions.indexWhere((v) => v.id == _current.id);

  // Group-level, from [OutfitDetailsPage.group] or the group fetch.
  String? _groupName;
  int? _coverOutfitId;

  /// The group's representative (same pick as [OutfitGroup.cover]),
  /// so the title doesn't change per swipe.
  Outfit get _primary => groupRepresentative(_versions, _coverOutfitId);

  List<String> get _effectiveSeasons => _current.seasons;
  List<String> get _effectiveStyle => _current.style;

  /// Gates "Set as Cover" / "Delete This Version"; with one version the
  /// app-bar Delete already covers deleting the group.
  bool get _hasMultipleVersions => _versionsResolved && _versions.length >= 2;

  bool get _atVersionLimit => _versions.length >= OutfitGroup.maxVersions;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    final group = widget.group;
    if (!widget.isNew && group != null && group.versions.isNotEmpty) {
      final versions = group.versions;
      _groupName = group.name;
      _coverOutfitId = group.coverOutfitId;
      _versions
        ..clear()
        ..addAll(versions);
      final filter = widget.versionFilter;
      if (filter != null) {
        final ids = {
          widget.outfit.id,
          for (final v in versions)
            if (filter(v)) v.id,
        };
        if (ids.length < versions.length) _shownIds = ids;
      }
      _currentIndex = math.max(
        0,
        _shown.indexWhere((o) => o.id == widget.outfit.id),
      );
      _versionsResolved = true;
    }
    // Planned days change here or on the calendar.
    _pinChanges = OutfitPinsNotifier.pinChanges.listen((change) {
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < _versions.length; i++) {
          final next = _versions[i].withPinChange(change);
          if (identical(_versions[i], _optimisticTags)) _optimisticTags = next;
          _versions[i] = next;
        }
      });
    });
    if (widget.outfit.garmentIds.isNotEmpty) _loadGarments();
    if (widget.isNew) {
      _isResolvingSavedStatus = !widget.showEditOutfitWhenSaved;
      _versionsResolved = true;
      _fetchOutfitDetails();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadGroupOutfits());
    }
  }

  @override
  void dispose() {
    _pinChanges?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadGroupOutfits() async {
    try {
      final group = await OutfitService().getOutfitGroup(widget.outfit.groupId);
      final outfits = group.versions;
      if (!mounted) return;
      if (outfits.isEmpty) {
        setState(() => _versionsResolved = true);
        return;
      }
      // Order isn't guaranteed; stay on the version showing.
      final currentId = _current.id;
      final filter = widget.versionFilter;
      setState(() {
        _groupName = group.name;
        _coverOutfitId = group.coverOutfitId;
        _versions
          ..clear()
          ..addAll(outfits);
        if (_shownIds != null && filter != null) {
          _shownIds!.addAll([
            for (final v in outfits)
              if (filter(v)) v.id,
          ]);
        }
        final matchedIndex = _shown.indexWhere((o) => o.id == currentId);
        _currentIndex = matchedIndex >= 0 ? matchedIndex : 0;
        _versionsResolved = true;
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentIndex);
      }
      _loadGarments();
    } catch (_) {
      // Leave the single seed version already showing.
      if (mounted) setState(() => _versionsResolved = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PopScope(
          canPop: (!widget.isNew || _saved) && !_isRegenerating,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            // A system back mid-render takes the same Stop Waiting confirm.
            if (_isRegenerating) {
              _stopWaitingForRegenerate();
            } else {
              _leaveNewOutfit();
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.pageBackground,
            extendBody: true,
            appBar: _buildAppBar(),
            body: Builder(
              builder: (bodyContext) => ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  8,
                  20,
                  _showsBottomActionButton
                      ? BottomActionButton.scrollClearance(bodyContext)
                      : 24 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _buildInfoCard(),
                  const SizedBox(height: 4),
                  _buildOutfitImage(),
                  if (_current.garmentIds.isNotEmpty) ...[
                    _buildGarmentSection(),
                  ],
                ],
              ),
            ),
            bottomNavigationBar: _buildBottomBar(),
          ),
        ),
        if (_isLeaving)
          Positioned.fill(
            child: LoadingOverlay(label: _l10n.deletingOutfitEllipsis),
          ),
        if (_isMoving)
          Positioned.fill(
            child: LoadingOverlay(label: _l10n.movingVersionEllipsis),
          ),
      ],
    );
  }

  AppToolBar _buildAppBar() {
    final items = [
      if (_isSaved)
        AppPopupMenu.item(
          value: _OutfitMenuAction.rename,
          icon: Icons.edit_outlined,
          label: _l10n.rename,
        ),
      // Only a `general` version can be attached.
      if (AssistantPage.canAsk &&
          _isSaved &&
          !_isRegenerating &&
          _current.groupType == OutfitGroupType.general)
        AppPopupMenu.item(
          value: _OutfitMenuAction.askAssistant,
          enabled: !_isDeleting,
          icon: Icons.chat_bubble_outline,
          label: _l10n.assistantAskUwearis,
        ),
      // The share card is built around the try-on photo.
      if (!_isRegenerating && _current.imageUrl.isNotEmpty)
        AppPopupMenu.item(
          value: _OutfitMenuAction.share,
          icon: Icons.share_outlined,
          label: _l10n.share,
        ),
      if (_isSaved)
        AppPopupMenu.item(
          value: _OutfitMenuAction.delete,
          enabled: !_isDeleting,
          icon: Icons.delete_outline,
          label: _l10n.deleteOutfitTitle,
          isDestructive: true,
        ),
    ];
    return AppToolBar(
      title: _title,
      onBack: widget.isNew ? _leaveNewOutfit : null,
      actions: [
        if (items.isNotEmpty)
          AppPopupMenu<_OutfitMenuAction>(
            variant: AppPopupMenuVariant.toolbar,
            onSelected: _handleMenuAction,
            items: items,
          ),
      ],
    );
  }

  void _handleMenuAction(_OutfitMenuAction action) {
    switch (action) {
      case _OutfitMenuAction.rename:
        _showRenameDialog();
        break;
      case _OutfitMenuAction.askAssistant:
        _askAssistant();
        break;
      case _OutfitMenuAction.share:
        _shareOutfit();
        break;
      case _OutfitMenuAction.delete:
        _deleteOutfit();
        break;
    }
  }

  void _askAssistant() {
    // The delete closes whatever is on top when it lands.
    if (_isDeleting) return;
    final attachment = AssistantOutfitAttachment.of(_current, title: _title);
    final onAsk = widget.onAskAssistant;
    if (onAsk == null) {
      AssistantPage.ask(context, attachment);
    } else if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.pop(context);
      onAsk(attachment);
    }
  }

  Widget _buildBottomBar() {
    if (_isResolvingSavedStatus) return const SizedBox.shrink();

    if (widget.isNew) {
      return BottomActionButton(
        label: _l10n.save,
        enabled: !_saved,
        onPressed: _save,
      );
    }

    return const SizedBox.shrink();
  }

  bool get _showsBottomActionButton =>
      !_isResolvingSavedStatus && widget.isNew && !_saved;

  /// Opens Add Outfit in version mode on this version's garments and
  /// background; the version it renders is swiped into view here.
  /// At [_maxVersions] the pill is disabled.
  Future<void> _openCreateAnotherVersion() async {
    if (_isAddingVersion || _atVersionLimit) return;
    setState(() => _isAddingVersion = true);
    final outfit = await Navigator.push<Outfit>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateOutfitPage(
          // A deleted garment can't go into a new version.
          initialGarments: [
            for (final g in _garments ?? const <Garment>[])
              if (!g.isDeleted) g,
          ],
          targetGroupId: _current.groupId,
          initialBackgroundId: _current.backgroundId,
          initialAdjustments: _current.garmentAdjustments,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _isAddingVersion = false);
    if (outfit == null) return;
    // Read before the swipe-in await so it still lands if the page closes.
    final outfits = ref.read(outfitsProvider.notifier);
    setState(() {
      _versions.add(outfit);
      _shownIds?.add(outfit.id);
      _currentIndex = _shown.length - 1;
    });
    _loadGarments();
    if (_pageController.hasClients) {
      await _pageController.animateToPage(
        _currentIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
    await outfits.refresh();
  }

  /// Only a saved, finished `general` version can be pinned.
  bool get _canPlanDay =>
      _isSaved &&
      !_isRegenerating &&
      _current.groupType == OutfitGroupType.general &&
      _current.status == 'completed';

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  /// [_current]'s planned days from today on.
  List<DateTime> get _upcomingPinnedDates {
    final today = _today();
    return [
      for (final d in _current.pinnedDates ?? const <DateTime>[])
        if (!d.isBefore(today)) d,
    ];
  }

  Widget _buildPlannedTag() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _canPlanDay && !_isPinFlowActive ? _planOutfitDay : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppDimens.minTouchTarget,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: CategoryTag(
                label: _l10n.dailyOutfitPlanned,
                icon: Icons.event_outlined,
                variant: CategoryTagVariant.header,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _planOutfitDay() async {
    if (_isPinFlowActive) return;
    setState(() => _isPinFlowActive = true);
    try {
      await _pickAndPinDay();
    } finally {
      if (mounted) setState(() => _isPinFlowActive = false);
    }
  }

  /// Picks a day for [_current]: an empty day is pinned at once; the
  /// outfit's own day asks to remove it, another outfit's day to replace it.
  Future<void> _pickAndPinDay() async {
    final target = _current;
    final day = await showOutfitPinDateSheet(
      context,
      outfit: target,
      today: _today(),
      hasOtherVersions: _hasMultipleVersions,
    );
    if (day == null || !mounted) return;
    final existing = ref.read(outfitPinsProvider(pinMonthOf(day))).value?[day];
    if (existing?.outfit.id == target.id) {
      await unpinOutfitDay(context, ref, day: day);
    } else {
      await pinOutfitToDay(context, ref, day: day, outfit: target);
    }
  }

  Widget _buildInfoCard() {
    return OutfitTagsHeader(
      style: _effectiveStyle,
      temperatureMinC: _current.suitableTempMinC,
      temperatureMaxC: _current.suitableTempMaxC,
      onEdit: _isSavingTags ? null : _openEditTagsSheet,
    );
  }

  /// Auto-saves on close if the selection changed. The target version is
  /// captured up front so a swipe while the sheet is open can't retarget it.
  Future<void> _openEditTagsSheet() async {
    if (_isSavingTags) return;
    final target = _current;
    final index = _currentVersionIndex;
    final edits = await showOutfitTagsSheet(context, target);
    if (edits == null || !mounted) return;
    await _saveTags(index, target, edits);
  }

  /// Optimistic; a failure rolls back to [target] and offers Retry.
  Future<void> _saveTags(int index, Outfit target, OutfitTagEdits edits) async {
    final updated = target.copyWith(
      style: edits.style,
      suitableTemperature: optimisticOutfitTemperature(
        target,
        edits.temperature,
      ),
    );
    // Read before the await so the sync still lands if the page is popped
    // meanwhile. Each is a no-op when it doesn't hold this version.
    final outfits = ref.read(outfitsProvider.notifier);
    final dailyOutfits = ref.read(dailyOutfitProvider.notifier);
    setState(() {
      _isSavingTags = true;
      if (index < _versions.length) {
        _versions[index] = updated;
        _optimisticTags = updated;
      }
    });

    bool holdsOwnWrite() =>
        index < _versions.length &&
        identical(_versions[index], _optimisticTags);

    void rollBack() {
      // Only undo our own optimistic write — a reload may have replaced it.
      // Planned days changed meanwhile are kept.
      if (holdsOwnWrite()) {
        _versions[index] = target.copyWith(
          pinnedDates: _versions[index].pinnedDates,
        );
      }
    }

    var retry = false;
    try {
      final saved = await OutfitService().updateOutfit(
        target.groupId,
        target.id,
        style: edits.style,
        suitableTemperature: edits.temperature,
      );
      // Going back to automatic is only known from the reply.
      final settled = (_optimisticTags ?? updated).copyWith(
        suitableTemperature: saved.suitableTemperature,
        temperatureBands: saved.temperatureBands,
      );
      if (mounted && holdsOwnWrite()) {
        setState(() => _versions[index] = settled);
      }
      outfits.updateOutfitTags(
        target.id,
        style: edits.style,
        suitableTemperature: settled.suitableTemperature,
        temperatureBands: settled.temperatureBands,
      );
      dailyOutfits.updateOutfit(settled);
    } on AuthExpiredException {
      if (!mounted) return;
      setState(rollBack);
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
      if (mounted) setState(rollBack);
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage update tags failed: $e');
      setState(rollBack);
      await showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitUpdateFailed),
        onRetry: () => retry = true,
      );
    } finally {
      _optimisticTags = null;
      if (mounted) setState(() => _isSavingTags = false);
    }
    // After the finally, or it would clear _isSavingTags under the retry.
    // From the rolled-back version, which keeps planned days changed since.
    if (retry && mounted) {
      final current = index < _versions.length ? _versions[index] : null;
      await _saveTags(
        index,
        current?.id == target.id ? current! : target,
        edits,
      );
    }
  }

  void _shareOutfit() {
    showOutfitShareSheet(
      context,
      imageUrl: _current.imageUrl,
      name: _title,
      style: [for (final s in _effectiveStyle) outfitTagLabel(_l10n, s)],
      seasons: [for (final s in _effectiveSeasons) outfitTagLabel(_l10n, s)],
      garmentImageUrls: [
        for (final g in _garments ?? const <Garment>[])
          if ((g.imageUrl ?? '').isNotEmpty) g.imageUrl!,
      ],
    );
  }

  Future<String?> _refreshImageUrlFor(Outfit outfit) async {
    final fresh = await fetchFreshOutfitImageUrl(outfit.groupId, outfit.id);
    // By id: the list may have been reloaded or a version deleted meanwhile.
    final i = _versions.indexWhere((v) => v.id == outfit.id);
    if (mounted && i >= 0) {
      setState(() => _versions[i] = _versions[i].copyWith(imageUrl: fresh));
    }
    return fresh;
  }

  Future<void> _setCover() async {
    if (_isSettingCover) return;
    final target = _current;
    final previous = _coverOutfitId;
    setState(() {
      _isSettingCover = true;
      _coverOutfitId = target.id;
    });
    try {
      await OutfitService().updateGroup(
        target.groupId,
        coverOutfitId: target.id,
      );
      unawaited(ref.read(outfitsProvider.notifier).refresh());
    } on AuthExpiredException {
      if (!mounted) return;
      setState(() => _coverOutfitId = previous);
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
      if (!mounted) return;
      setState(() => _coverOutfitId = previous);
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage._setCover failed: $e');
      setState(() => _coverOutfitId = previous);
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitUpdateFailed),
      );
    } finally {
      if (mounted) setState(() => _isSettingCover = false);
    }
  }

  Future<void> _moveVersion() async {
    if (_isMoveFlowActive) return;
    setState(() => _isMoveFlowActive = true);
    try {
      await _pickTargetAndMove();
    } finally {
      if (mounted) setState(() => _isMoveFlowActive = false);
    }
  }

  /// Moves [_current] to the picked group, or to one of its own. Its last
  /// version takes the page along: Details reopens on the target.
  Future<void> _pickTargetAndMove() async {
    final target = _current;
    final wasLast = _versions.length <= 1;
    final choice = await Navigator.push<OutfitGroupPick>(
      context,
      MaterialPageRoute(
        builder: (_) => OutfitGroupPickerPage(
          purpose: OutfitGroupPickerPurpose.moveVersion,
          sourceGroupId: target.groupId,
          offersNewGroup: !wasLast,
        ),
      ),
    );
    if (choice == null || !mounted) return;

    // Read before the await: the page may be gone when it lands.
    final outfits = ref.read(outfitsProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    final overlay = Overlay.of(context, rootOverlay: true);
    final l10n = _l10n;
    final into = choice.group;
    setState(() => _isMoving = true);
    try {
      final group = into == null
          ? await OutfitService().moveOutfitsToNewGroup([
              target.id,
            ], name: choice.newName!)
          : await OutfitService().moveOutfits(
              into.groupId,
              outfitIds: [target.id],
            );
      outfits.moveOutfitVersion(target.id, group);
      showAppSnackBarOn(
        overlay,
        l10n.versionMovedTo(outfitGroupTitle(l10n, group)),
      );
      _applyMove(target, group, wasLast: wasLast);
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      debugLog('OutfitDetailsPage._moveVersion failed: $e');
      final refused = e is ApiException && OutfitService.isRequestRefused(e);
      // A refusal means the list was stale (a full or deleted target).
      // Otherwise the move may have landed: the fresh list tells.
      OutfitGroup? listed;
      try {
        await outfits.refresh();
        listed = groupWithOutfit(
          container.read(outfitsProvider).value,
          target.id,
        );
      } catch (_) {}
      if (!mounted) return;
      if (!refused && listed != null && listed.groupId != target.groupId) {
        showAppSnackBarOn(
          overlay,
          l10n.versionMovedTo(outfitGroupTitle(l10n, listed)),
        );
        _applyMove(target, listed, wasLast: wasLast);
        return;
      }
      final full =
          e is ApiException && e.errorCode == outfitGroupVersionLimitErrorCode;
      showErrorDialog(
        context,
        message: full
            ? _l10n.outfitVersionLimitReached(OutfitGroup.maxVersions)
            : refused || listed != null
            ? apiErrorMessage(_l10n, e, fallback: _l10n.versionMoveFailed)
            : _l10n.versionMoveOutcomeUnknown,
      );
    } finally {
      if (mounted) setState(() => _isMoving = false);
    }
  }

  /// [target] now lives in [group]: the page drops it, or follows it there
  /// when it was the group's last version.
  void _applyMove(Outfit target, OutfitGroup group, {required bool wasLast}) {
    if (!mounted) return;
    if (wasLast) {
      final moved = group.versions.firstWhere(
        (v) => v.id == target.id,
        orElse: () => target,
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => OutfitDetailsPage(
            outfit: moved,
            group: group,
            onAskAssistant: widget.onAskAssistant,
          ),
        ),
      );
      return;
    }
    setState(() {
      _versions.removeWhere((v) => v.id == target.id);
      _shownIds?.remove(target.id);
      if (_shownIds != null && _shown.isEmpty) _shownIds = null;
      if (_coverOutfitId == target.id) _coverOutfitId = null;
      _currentIndex = _currentIndex.clamp(0, _shown.length - 1);
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(_currentIndex);
    }
    _loadGarments();
  }

  /// Re-renders the current version in place. Confirms first: it's a paid
  /// AI call.
  Future<void> _regenerateImage() async {
    if (_isRegenerating || _isRegenerateFlowActive) return;
    _isRegenerateFlowActive = true;
    try {
      await _confirmAndRegenerate();
    } finally {
      _isRegenerateFlowActive = false;
    }
  }

  Future<void> _confirmAndRegenerate() async {
    if (!await ensureVirtualModelReady(context, ref) || !mounted) return;
    final target = _current;
    final retryingUnknown = _regenerateKeyOutfitId == target.id;

    final title = target.imageUrl.isEmpty
        ? _l10n.generateTryOnConfirmTitle
        : _l10n.regenerateOutfitConfirmTitle;
    final body = target.imageUrl.isEmpty
        ? _l10n.generateTryOnConfirmBody
        : _l10n.regenerateOutfitConfirmBody;
    final int? backgroundId;
    if (retryingUnknown) {
      // A retry of the unknown attempt keeps its background (and, when the
      // backend can report status, its key and body), so no picker. Re-asking
      // a backend that can't report status may render again; that dialog
      // already says so, in place of the plain confirm.
      final ok = _regenerateStatusUnavailable
          ? await showRetryWhileUnknownDialog(context)
          : await showConfirmDialog(
              context,
              title: title,
              body: body,
              confirmLabel: _tryOnLabelFor(target),
            );
      if (!ok || !mounted) return;
      backgroundId = _regenerateBackgroundId;
    } else {
      final confirmed = await showTryOnConfirmDialog(
        context,
        title: title,
        body: body,
        confirmLabel: _tryOnLabelFor(target),
        initialBackgroundId: target.backgroundId,
      );
      if (confirmed == null || !mounted) return;
      backgroundId = confirmed.backgroundId;
    }
    if (!await ensureAiConsent(context) || !mounted || _isRegenerating) return;

    final key = retryingUnknown && !_regenerateStatusUnavailable
        ? _regenerateKey!
        : newIdempotencyKey();
    final index = _currentVersionIndex;
    // All read before the await: the page may be gone when it lands.
    final overlay = Overlay.of(context, rootOverlay: true);
    final points = ref.read(pointsProvider.notifier);
    final l10n = _l10n;
    final outfits = ref.read(outfitsProvider.notifier);
    // Outlives this page: the render goes on after Stop Waiting.
    final container = ProviderScope.containerOf(context, listen: false);
    final session = PendingTryOnStore.session;
    setState(() => _isRegenerating = true);
    try {
      final outfit = await sendKeyedTryOn(
        key: key,
        session: session,
        regeneratedOutfitId: target.id,
        send: () => OutfitService().regenerateOutfit(
          target.groupId,
          target.id,
          backgroundId: backgroundId,
          idempotencyKey: key,
        ),
      );
      _regenerateKey = null;
      _regenerateKeyOutfitId = null;
      if (PendingTryOnStore.session == session) {
        // The image is overwritten at the same URL, so bump the cache key
        // every consumer reads or they keep serving the old bytes.
        ImageCacheBust.bump(outfitImageCacheKey(target.id));
        unawaited(outfits.refresh());
        unawaited(announceRemainingPoints(overlay, l10n, points));
      }
      if (!mounted) return;
      setState(() => _versions[index] = outfit);
    } on TryOnStillRunning catch (e) {
      _regenerateKey = key;
      _regenerateKeyOutfitId = target.id;
      _regenerateBackgroundId = backgroundId;
      _regenerateStatusUnavailable = e.statusUnavailable;
      if (!mounted) return;
      showErrorDialog(
        context,
        message: e.statusUnavailable
            ? _l10n.tryOnOutcomeUnknown
            : _l10n.tryOnStillRendering(_tryOnLabelFor(target)),
      );
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended before the outcome was known: not a failure. Kept
      // like an unknown outcome, so a retry here replays this key.
      _regenerateKey = key;
      _regenerateKeyOutfitId = target.id;
      _regenerateBackgroundId = backgroundId;
      _regenerateStatusUnavailable = false;
    } catch (e) {
      // Definitive: the next attempt is a new request (its quota was
      // released).
      _regenerateKey = null;
      _regenerateKeyOutfitId = null;
      if (e is ApiException && e.errorCode == backgroundNotFoundErrorCode) {
        // Deleted after the list loaded: the next confirm reloads it.
        container.invalidate(backgroundsProvider);
      }
      if (!mounted) return;
      debugLog('OutfitDetailsPage._regenerateImage failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(
          _l10n,
          e,
          fallback: _l10n.failedToGenerateOutfit,
        ),
      );
    } finally {
      if (mounted) setState(() => _isRegenerating = false);
    }
  }

  /// Leaves mid-regenerate; the render goes on and is applied if it lands.
  Future<void> _stopWaitingForRegenerate() async {
    final stop = await showStopWaitingDialog(context);
    if (!stop || !mounted || !_isRegenerating) return;
    Navigator.pop(context);
  }

  Widget _buildOutfitImage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppDimens.outfitPhotoRadius),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() => _currentIndex = index);
                    _loadGarments();
                  },
                  itemCount: _shown.length,
                  itemBuilder: (_, index) {
                    final outfit = _shown[index];
                    if (outfit.imageUrl.isEmpty) {
                      return OutfitGarmentCollage(
                        garmentIds: outfit.garmentIds,
                      );
                    }
                    // Survives URL re-signing; versioned by _regenerateImage.
                    final cacheKey = outfit.displayImageCacheKey;
                    return GestureDetector(
                      onTap: () => showFullscreenImage(
                        context,
                        imageUrl: outfit.imageUrl,
                        cacheKey: cacheKey,
                        onRefreshUrl: () => _refreshImageUrlFor(outfit),
                      ),
                      child: RefreshableNetworkImage(
                        key: ValueKey(cacheKey),
                        imageUrl: outfit.imageUrl,
                        cacheKey: cacheKey,
                        fit: BoxFit.cover,
                        errorLabel: _l10n.failedToLoadImage,
                        onRefreshUrl: () => _refreshImageUrlFor(outfit),
                      ),
                    );
                  },
                ),
                if (!_isRegenerating)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: _showsVersionMenu
                        ? _buildVersionMenuButton()
                        : _buildTryOnBadge(),
                  ),
                if (!_isRegenerating && _upcomingPinnedDates.isNotEmpty)
                  Positioned(
                    top: 8,
                    left: 12,
                    right: 60,
                    child: _buildPlannedTag(),
                  ),
                if (!_isRegenerating && _canAddVersion)
                  Positioned(
                    right: 12,
                    bottom: 8,
                    // While filtered, the hidden versions come first: a
                    // new version is added to the whole group.
                    child: _shownIds != null
                        ? PillButton(
                            key: const ValueKey('outfit-details-clear-filter'),
                            icon: Icons.filter_alt_off_outlined,
                            label: _l10n.outfitVersionsClearFilter,
                            onPressed: _showAllVersions,
                          )
                        : PillButton(
                            icon: Icons.add,
                            label: _l10n.addVersionButton,
                            enabled: !_isAddingVersion && !_atVersionLimit,
                            onPressed: _openCreateAnotherVersion,
                          ),
                  ),
                if (_isRegenerating)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        AppDimens.outfitPhotoRadius,
                      ),
                      child: LoadingOverlay(
                        label: _l10n.generatingTryOnEllipsis,
                        actionLabel: _l10n.stopWaiting,
                        onAction: _stopWaitingForRegenerate,
                        frosted: true,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        _buildVersionIndicator(),
      ],
    );
  }

  /// Until Save, a new outfit is discarded via "Don't Save" on leave.
  bool get _isSaved => !widget.isNew || _saved;

  bool get _canAddVersion => _isSaved && widget.showEditOutfitWhenSaved;

  Widget _buildVersionIndicator() {
    final shown = _shown;
    if (!_versionsResolved || shown.length < 2) {
      return const SizedBox(height: AppDimens.sectionSpacing);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: AppDimens.sectionSpacing),
      child: CarouselDotsIndicator(
        count: shown.length,
        currentIndex: _currentIndex,
      ),
    );
  }

  void _showAllVersions() {
    setState(() {
      _currentIndex = _currentVersionIndex;
      _shownIds = null;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(_currentIndex);
  }

  /// The try-on action's name and icon for the version shown.
  String get _tryOnLabel => _tryOnLabelFor(_current);

  String _tryOnLabelFor(Outfit outfit) =>
      outfit.imageUrl.isEmpty ? _l10n.generateTryOn : _l10n.regenerateTryOn;

  IconData get _tryOnIcon =>
      _current.imageUrl.isEmpty ? Icons.auto_awesome_outlined : Icons.refresh;

  Widget _buildTryOnBadge() {
    return Tooltip(
      message: _tryOnLabel,
      child: CardCornerBadge.photoOverlay(
        icon: _tryOnIcon,
        onTap: _regenerateImage,
      ),
    );
  }

  /// The photo's ⋯ menu acts on the version shown: Schedule, plus the
  /// version actions with several versions.
  bool get _showsVersionMenu =>
      _hasMultipleVersions || _canPlanDay || _canMoveVersion;

  /// Only a saved `general` version can move, to another `general` group.
  bool get _canMoveVersion =>
      _isSaved &&
      _versionsResolved &&
      !_isRegenerating &&
      _current.groupType == OutfitGroupType.general;

  Widget _buildVersionMenuButton() {
    return AppPopupMenu<_VersionMenuAction>(
      onSelected: _handleVersionMenuAction,
      items: [
        if (_canPlanDay)
          AppPopupMenu.item(
            value: _VersionMenuAction.wearOnDay,
            enabled: !_isPinFlowActive,
            icon: Icons.event_outlined,
            label: _l10n.schedule,
          ),
        if (_hasMultipleVersions && _current.id != _primary.id)
          AppPopupMenu.item(
            value: _VersionMenuAction.setCover,
            enabled: !_isSettingCover,
            icon: Icons.push_pin_outlined,
            label: _l10n.setAsCover,
          ),
        if (_canMoveVersion)
          AppPopupMenu.item(
            value: _VersionMenuAction.move,
            enabled: !_isMoveFlowActive && !_isDeleting,
            icon: Icons.drive_file_move_outline,
            label: _l10n.moveVersion,
          ),
        AppPopupMenu.item(
          value: _VersionMenuAction.tryOn,
          icon: _tryOnIcon,
          label: _tryOnLabel,
        ),
        if (_hasMultipleVersions)
          AppPopupMenu.item(
            value: _VersionMenuAction.delete,
            enabled: !_isDeleting,
            icon: Icons.delete_outline,
            label: _l10n.deleteThisVersion,
            isDestructive: true,
          ),
      ],
      trigger: CardCornerBadge.photoOverlay(icon: Icons.more_horiz),
    );
  }

  void _handleVersionMenuAction(_VersionMenuAction action) {
    switch (action) {
      case _VersionMenuAction.wearOnDay:
        _planOutfitDay();
        break;
      case _VersionMenuAction.setCover:
        _setCover();
        break;
      case _VersionMenuAction.move:
        _moveVersion();
        break;
      case _VersionMenuAction.tryOn:
        _regenerateImage();
        break;
      case _VersionMenuAction.delete:
        _deleteThisOutfit();
        break;
    }
  }

  Widget _buildGarmentSection() {
    return OutfitGarmentSection(
      garments: _garments,
      garmentCount: _current.garmentIds.length,
      isLoading: _isLoadingGarments && !_isRegenerating,
      onGarmentTap: _openGarmentDetail,
      error: _garmentsError,
      onRetry: _loadGarments,
      adjustments: _current.garmentAdjustments,
    );
  }

  /// A garment restored from the dialog ("Add Back to Closet") is swapped
  /// in locally so its warning badge clears without a re-fetch.
  Future<void> _openGarmentDetail(Garment g) =>
      showGarmentDetailDialog(context, ref, g, onChanged: _replaceGarment);

  void _replaceGarment(Garment garment) {
    setState(() {
      _garments = _garments
          ?.map((existing) => existing.id == garment.id ? garment : existing)
          .toList();
    });
  }

  Future<void> _fetchOutfitDetails() async {
    final requested = _versions[0];
    try {
      final outfit = await OutfitService().getOutfit(
        widget.outfit.groupId,
        widget.outfit.id,
      );
      if (!mounted) return;
      // A local edit (a regenerate, …) replaced the version meanwhile:
      // this older read must not undo it.
      if (!identical(_versions[0], requested)) return;
      // isNew never loads sibling versions.
      setState(() => _versions[0] = outfit);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isResolvingSavedStatus = false);
    }
  }

  /// Called from several uncoordinated places; skips the fetch (and its
  /// loading flicker) when the id set is already loaded or being loaded.
  Future<void> _loadGarments() async {
    final outfitId = _current.id;
    final idsToLoad = _current.garmentIds.toSet();
    // The latest load already fetches this set: let it land instead of
    // superseding it with an identical fetch.
    if (_isLoadingGarments && setEquals(_loadingGarmentIds, idsToLoad)) return;
    // Bumped before the early return too, so a load still in flight for
    // another version can't overwrite the set already showing.
    final request = ++_garmentsRequest;
    if (_garments != null && setEquals(_loadedGarmentIds, idsToLoad)) {
      if (_isLoadingGarments) setState(() => _isLoadingGarments = false);
      return;
    }

    _loadingGarmentIds = idsToLoad;
    setState(() {
      _isLoadingGarments = true;
      _garmentsError = null;
    });
    try {
      final garments = await loadOutfitGarments(
        idsToLoad,
        cached: ref.read(garmentsProvider).value ?? const [],
        outfitId: outfitId,
      );
      if (mounted && request == _garmentsRequest) {
        setState(() {
          _garments = garments;
          _loadedGarmentIds = idsToLoad;
        });
      }
    } on AuthExpiredException {
      if (mounted && request == _garmentsRequest) {
        await AuthExpiredHandler.handle(context);
      }
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      debugLog('Failed to load garments for outfit $outfitId: $e');
      if (mounted && request == _garmentsRequest) {
        setState(() {
          _garments = null;
          _loadedGarmentIds = null;
          _garmentsError = e;
        });
      }
    } finally {
      if (mounted && request == _garmentsRequest) {
        setState(() => _isLoadingGarments = false);
      }
    }
  }

  /// The outfit is already persisted; this only confirms, without leaving.
  void _save() {
    if (_saved) return;
    setState(() => _saved = true);
    ref.read(outfitsProvider.notifier).refresh();
    showFeedbackOverlay(context, message: _l10n.outfitSaved);
  }

  /// Pops `true` on Save so Add Outfit shows its confirmation; Don't Save
  /// deletes the whole group first.
  Future<void> _leaveNewOutfit() async {
    if (_saved) {
      Navigator.pop(context);
      return;
    }

    final choice = await showSaveChangesDialog(
      context,
      title: _l10n.saveOutfitPromptTitle,
      body: _l10n.saveOutfitPromptBody,
    );
    if (!mounted || choice == SaveChangesChoice.cancel) return;

    if (choice == SaveChangesChoice.save) {
      ref.read(outfitsProvider.notifier).refresh();
      Navigator.pop(context, true);
      return;
    }

    setState(() => _isLeaving = true);
    try {
      await OutfitService().deleteGroup(widget.outfit.groupId);
      if (!mounted) return;
      ref.read(outfitsProvider.notifier).removeGroup(widget.outfit.groupId);
      Navigator.pop(context, false);
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage._leaveNewOutfit failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitDeleteFailed),
      );
    } finally {
      if (mounted) setState(() => _isLeaving = false);
    }
  }

  /// App-bar Delete: always the whole group.
  Future<void> _deleteOutfit() => _confirmThenDeleteGroup();

  Future<void> _confirmThenDeleteGroup() async {
    final ok = await showConfirmDialog(
      context,
      title: _l10n.deleteOutfitTitle,
      body: _l10n.deleteOutfitGroupConfirmation,
      confirmLabel: _l10n.delete,
      destructive: true,
    );
    if (ok != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await OutfitService().deleteGroup(widget.outfit.groupId);
      ref.read(outfitsProvider.notifier).removeGroup(widget.outfit.groupId);
      final feedback = ref.read(outfitFeedbackProvider.notifier);
      if (mounted) Navigator.pop(context);
      feedback.state = OutfitFeedbackKind.deleted;
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage._confirmThenDeleteGroup failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitDeleteFailed),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  /// Deletes only the shown version; the last one takes the group with it.
  Future<void> _deleteThisOutfit() async {
    if (_isDeleting) return;
    if (_versions.length <= 1) {
      await _confirmThenDeleteGroup();
      return;
    }

    final target = _current;
    final ok = await showConfirmDialog(
      context,
      title: _l10n.deleteOutfitTitle,
      body: _l10n.deleteOutfitConfirmation,
      confirmLabel: _l10n.delete,
      destructive: true,
    );
    if (ok != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await OutfitService().deleteOutfit(target.groupId, target.id);
      if (!mounted) return;
      setState(() {
        _versions.remove(target);
        // The last shown version is gone: show the rest of the group.
        if (_shownIds != null && _shown.isEmpty) _shownIds = null;
        _currentIndex = _currentIndex.clamp(0, _shown.length - 1);
      });
      if (_pageController.hasClients) {
        _pageController.jumpToPage(_currentIndex);
      }
      _loadGarments();
      // Re-fetched so the card shows the backend's cover once [target] was
      // it. Unawaited: the list re-fetch mustn't keep this page's actions
      // disabled.
      unawaited(ref.read(outfitsProvider.notifier).refresh());
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage._deleteThisOutfit failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitDeleteFailed),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  String get _title => outfitDisplayTitle(
    _l10n,
    groupName: _groupName,
    name: _primary.name,
    seasons: _effectiveSeasons,
    style: _effectiveStyle,
  );

  Future<void> _showRenameDialog() async {
    final result = await showTextInputDialog(
      context,
      title: _l10n.renameOutfit,
      hint: _l10n.outfitNameLabel,
      initialValue: _title,
    );

    if (result == null || !mounted) return;
    try {
      await OutfitService().updateGroup(_primary.groupId, name: result);
      if (!mounted) return;
      setState(() => _groupName = result);
      ref
          .read(outfitsProvider.notifier)
          .updateGroupName(_primary.groupId, name: result);
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Its session ended meanwhile; whatever ended it owns the UI now.
    } catch (e) {
      if (!mounted) return;
      debugLog('OutfitDetailsPage rename failed: $e');
      showErrorDialog(
        context,
        message: apiErrorMessage(_l10n, e, fallback: _l10n.outfitUpdateFailed),
      );
    }
  }
}
