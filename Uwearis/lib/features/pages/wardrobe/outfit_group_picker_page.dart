import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/outfit.dart';
import '../../../data/outfit_group.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/action_disc_button.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/overlays/text_input_dialog.dart';
import '../../widgets/outfit/outfit_grid.dart';
import '../../widgets/outfit/outfit_title.dart';

/// The picked outfit group: an existing [group], or a new group named
/// [newName] when [group] is null.
typedef OutfitGroupPick = ({OutfitGroup? group, String? newName});

/// What the picked group receives; sets the page's wording.
enum OutfitGroupPickerPurpose {
  /// A version of another group moves in.
  moveVersion,

  /// A copy of a trip outfit is added.
  copyTripOutfit,
}

/// Picks one of the user's `general` outfit groups; pops with an
/// [OutfitGroupPick], or null. The move or copy itself is the caller's.
class OutfitGroupPickerPage extends ConsumerStatefulWidget {
  final OutfitGroupPickerPurpose purpose;

  /// The group the version comes from, left off the list.
  final int? sourceGroupId;

  /// Shows the toolbar's ＋ for a new group.
  final bool offersNewGroup;

  /// Pre-filled in the new group's name dialog, confirmable unchanged.
  final String? suggestedName;

  const OutfitGroupPickerPage({
    super.key,
    required this.purpose,
    this.sourceGroupId,
    this.offersNewGroup = true,
    this.suggestedName,
  });

  @override
  ConsumerState<OutfitGroupPickerPage> createState() =>
      _OutfitGroupPickerPageState();
}

class _OutfitGroupPickerPageState extends ConsumerState<OutfitGroupPickerPage> {
  AppLocalizations get _l10n => AppLocalizations.of(context);

  bool get _isCopy => widget.purpose == OutfitGroupPickerPurpose.copyTripOutfit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.listenManual(outfitsProvider, (_, next) {
        if (isSettledAuthExpiry(next) && mounted) {
          AuthExpiredHandler.handle(context);
        }
      });
      ref.read(outfitsProvider.notifier).refreshIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(outfitsProvider);
    final targets = groupsAsync.whenData(
      (groups) => [
        for (final g in groups)
          if (g.groupId != widget.sourceGroupId &&
              g.type == OutfitGroupType.general &&
              g.cover != null)
            g,
      ],
    );
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(
        title: _isCopy ? _l10n.copyTripOutfitTitle : _l10n.moveVersionTitle,
        actions: [
          if (widget.offersNewGroup)
            ActionDiscButton(
              tooltip: _l10n.addOutfitGroup,
              icon: const Icon(
                Icons.add,
                size: ActionDisc.iconSize,
                color: AppColors.icon,
              ),
              onPressed: _showNewOutfitDialog,
            ),
        ],
      ),
      body: Builder(
        builder: (bodyContext) => targets.when(
          loading: () => const Center(child: AppSpinner()),
          error: (e, _) => ErrorStateWidget(
            error: e,
            onRetry: () => ref.read(outfitsProvider.notifier).refresh(),
          ),
          data: (groups) => OutfitGrid(
            outfits: [for (final g in groups) g.cover!],
            groupNameOf: (o) => groupOf(o, groups)?.name,
            onRefresh: () => ref.read(outfitsProvider.notifier).refresh(),
            emptyMessage: _isCopy ? _l10n.noOutfitsYet : _l10n.noOtherOutfits,
            padding: AppDimens.pageGridPadding.copyWith(
              bottom:
                  AppDimens.pageGridPadding.bottom +
                  MediaQuery.paddingOf(bodyContext).bottom,
            ),
            onOutfitTap: (cover) {
              final group = groupOf(cover, groups);
              if (group != null) _confirmTarget(group);
            },
          ),
        ),
      ),
    );
  }

  Future<void> _confirmTarget(OutfitGroup group) async {
    if (group.versionCount >= OutfitGroup.maxVersions) {
      await showErrorDialog(
        context,
        message: _l10n.outfitVersionLimitReached(OutfitGroup.maxVersions),
      );
      return;
    }
    final title = outfitGroupTitle(_l10n, group);
    final ok = await showConfirmDialog(
      context,
      title: _isCopy
          ? _l10n.copyTripOutfitConfirmTitle
          : _l10n.moveVersionConfirmTitle,
      body: _isCopy
          ? _l10n.copyTripOutfitConfirmBody(title)
          : _l10n.moveVersionConfirmBody(title),
      confirmLabel: _isCopy
          ? _l10n.copyTripOutfitConfirm
          : _l10n.moveVersionConfirm,
    );
    if (ok && mounted) {
      Navigator.pop<OutfitGroupPick>(context, (group: group, newName: null));
    }
  }

  Future<void> _showNewOutfitDialog() async {
    final suggested = widget.suggestedName?.trim() ?? '';
    final name = await showTextInputDialog(
      context,
      title: _l10n.addOutfitGroup,
      hint: _l10n.outfitNameLabel,
      initialValue: suggested,
      requireChange: suggested.isEmpty,
      confirmLabel: _isCopy
          ? _l10n.copyTripOutfitConfirm
          : _l10n.moveVersionConfirm,
    );
    if (name == null || !mounted) return;
    Navigator.pop<OutfitGroupPick>(context, (group: null, newName: name));
  }
}
