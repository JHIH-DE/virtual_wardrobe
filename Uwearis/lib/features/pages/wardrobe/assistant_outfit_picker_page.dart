import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/buttons/outfit_temperature_style_filter.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/outfit/outfit_grid.dart';

/// A picked version and its outfit's name, which versions don't carry.
typedef PickedOutfit = ({Outfit outfit, String? groupName});

/// Picks the outfits attached to a message, as `AssistantGarmentPickerPage`
/// does garments. Each card is the version Outfits shows for it.
class AssistantOutfitPickerPage extends ConsumerStatefulWidget {
  final Set<int> initial;

  /// The most that can be checked at once.
  final int limit;

  const AssistantOutfitPickerPage({
    super.key,
    required this.initial,
    required this.limit,
  });

  @override
  ConsumerState<AssistantOutfitPickerPage> createState() =>
      _AssistantOutfitPickerPageState();
}

class _AssistantOutfitPickerPageState
    extends ConsumerState<AssistantOutfitPickerPage> {
  final _filter = OutfitTemperatureStyleFilter();
  late final Set<int> _selected = {...widget.initial};
  bool _popped = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.listenManual(outfitsProvider, (_, next) {
        if (isSettledAuthExpiry(next) && mounted) {
          AuthExpiredHandler.handle(context);
        }
      }, fireImmediately: true);
      ref.read(outfitsProvider.notifier).refreshIfNeeded();
      // A manual outfit is drawn from the closet's garments.
      ref.read(garmentsProvider.notifier).refreshIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(outfitsProvider);
    final groups = groupsAsync.value ?? const <OutfitGroup>[];
    final selected = _selectedIn(groups);
    final changed =
        groupsAsync.hasValue && !setEquals(selected, widget.initial);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      extendBody: true,
      appBar: AppToolBar(
        title: _l10n.navOutfits,
        actions: [
          _filter.buildButton(_l10n, [
            for (final g in groups) ...g.versions,
          ], onChanged: () => setState(() {})),
        ],
      ),
      bottomNavigationBar: BottomActionButton(
        label: _l10n.assistantAttachDone(selected.length),
        onPressed: changed ? () => _confirm(groups) : null,
      ),
      body: groupsAsync.when(
        loading: () => const Center(child: AppSpinner()),
        error: (e, _) => ErrorStateWidget(
          error: e,
          onRetry: () => ref.read(outfitsProvider.notifier).refresh(),
        ),
        data: (groups) => Builder(
          builder: (bodyContext) => OutfitGrid(
            outfits: _cards(groups),
            groupNameOf: (o) => groupOf(o, groups)?.name,
            isSelected: (o) => _selected.contains(o.id),
            onRefresh: () => ref.read(outfitsProvider.notifier).refresh(),
            emptyMessage: _l10n.noOutfitsYet,
            padding: AppDimens.pageGridPadding.copyWith(
              bottom: changed
                  ? BottomActionButton.scrollClearance(bodyContext)
                  : 24 + MediaQuery.paddingOf(context).bottom,
            ),
            onOutfitTap: (o) => _toggle(o, selected),
          ),
        ),
      ),
    );
  }

  /// What is checked, without versions no longer listed: they couldn't be
  /// seen or unchecked.
  Set<int> _selectedIn(List<OutfitGroup> groups) => _selected.intersection({
    for (final g in groups)
      for (final o in g.versions) o.id,
  });

  /// The cards Outfits shows, but a checked version always stands for its
  /// outfit, so clearing a filter can't hide it behind the cover.
  List<Outfit> _cards(List<OutfitGroup> groups) => [
    for (final card in _filter.applyToGroups(groups))
      ...switch (groupOf(
            card,
            groups,
          )?.versions.where((o) => _selected.contains(o.id)).toList() ??
          const <Outfit>[]) {
        [] => [card],
        final checked => checked,
      },
  ];

  void _toggle(Outfit outfit, Set<int> selected) {
    if (!selected.contains(outfit.id) && selected.length >= widget.limit) {
      showAppSnackBar(context, _l10n.assistantAttachmentLimitReached);
      return;
    }
    setState(() {
      if (!_selected.remove(outfit.id)) _selected.add(outfit.id);
    });
  }

  void _confirm(List<OutfitGroup> groups) {
    // A second tap during the pop would close the assistant too.
    if (_popped) return;
    _popped = true;
    final byId = <int, PickedOutfit>{
      for (final g in groups)
        for (final o in g.versions) o.id: (outfit: o, groupName: g.name),
    };
    Navigator.pop(context, [for (final id in _selected) ?byId[id]]);
  }
}
