import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/outfit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/outfit/outfit_grid.dart';
import 'outfit_version_picker_page.dart';

/// Pick an outfit, then a version ([OutfitVersionPickerPage]), for
/// [purpose]; pops with the chosen [Outfit] or null.
class OutfitPickerPage extends ConsumerStatefulWidget {
  final OutfitPickPurpose purpose;
  final Set<int> packedGarmentIds;
  final Set<int> addedOutfitIds;

  const OutfitPickerPage({
    super.key,
    this.purpose = OutfitPickPurpose.trip,
    this.packedGarmentIds = const {},
    this.addedOutfitIds = const {},
  });

  @override
  ConsumerState<OutfitPickerPage> createState() => _OutfitPickerPageState();
}

class _OutfitPickerPageState extends ConsumerState<OutfitPickerPage> {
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

  Future<void> _pickVersion(Outfit outfit) async {
    final version = await Navigator.push<Outfit>(
      context,
      MaterialPageRoute(
        builder: (_) => OutfitVersionPickerPage(
          outfit: outfit,
          purpose: widget.purpose,
          group: groupOf(outfit, ref.read(outfitsProvider).value),
          packedGarmentIds: widget.packedGarmentIds,
          addedOutfitIds: widget.addedOutfitIds,
        ),
      ),
    );
    if (version != null && mounted) Navigator.pop(context, version);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groupsAsync = ref.watch(outfitsProvider);
    final outfitsAsync = groupsAsync.whenData(outfitGroupCovers);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(title: l10n.selectAnOutfitTitle),
      body: outfitsAsync.when(
        loading: () => const Center(child: AppSpinner()),
        error: (e, _) => ErrorStateWidget(
          error: e,
          onRetry: () => ref.read(outfitsProvider.notifier).refresh(),
        ),
        data: (outfits) => OutfitGrid(
          outfits: outfits,
          groupNameOf: (o) => groupOf(o, groupsAsync.value)?.name,
          onRefresh: () => ref.read(outfitsProvider.notifier).refresh(),
          emptyMessage: l10n.noOutfitsYet,
          padding: AppDimens.pageGridPadding,
          onOutfitTap: _pickVersion,
        ),
      ),
    );
  }
}
