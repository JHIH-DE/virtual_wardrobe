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

/// Where a version goes: an existing [group], or a new group named
/// [newName] when [group] is null.
typedef OutfitMoveTarget = ({OutfitGroup? group, String? newName});

/// Picks the outfit group a version of [sourceGroupId] moves to; pops with
/// an [OutfitMoveTarget], or null. The move itself is the caller's.
class MoveOutfitVersionPage extends ConsumerStatefulWidget {
  final int sourceGroupId;

  /// Offers a group of its own; pointless for a group's only version.
  final bool canSplit;

  const MoveOutfitVersionPage({
    super.key,
    required this.sourceGroupId,
    required this.canSplit,
  });

  @override
  ConsumerState<MoveOutfitVersionPage> createState() =>
      _MoveOutfitVersionPageState();
}

class _MoveOutfitVersionPageState extends ConsumerState<MoveOutfitVersionPage> {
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
        title: _l10n.moveVersionTitle,
        actions: [
          if (widget.canSplit)
            ActionDiscButton(
              tooltip: _l10n.moveToNewOutfit,
              icon: const Icon(
                Icons.add,
                size: ActionDisc.iconSize,
                color: AppColors.icon,
              ),
              onPressed: _showMoveToNewOutfitDialog,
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
            emptyMessage: _l10n.noOtherOutfits,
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
    final ok = await showConfirmDialog(
      context,
      title: _l10n.moveVersionConfirmTitle,
      body: _l10n.moveVersionConfirmBody(outfitGroupTitle(_l10n, group)),
      confirmLabel: _l10n.moveVersionConfirm,
    );
    if (ok && mounted) {
      Navigator.pop<OutfitMoveTarget>(context, (group: group, newName: null));
    }
  }

  Future<void> _showMoveToNewOutfitDialog() async {
    final name = await showTextInputDialog(
      context,
      title: _l10n.moveToNewOutfit,
      hint: _l10n.outfitNameLabel,
      confirmLabel: _l10n.moveVersionConfirm,
    );
    if (name == null || !mounted) return;
    Navigator.pop<OutfitMoveTarget>(context, (group: null, newName: name));
  }
}
