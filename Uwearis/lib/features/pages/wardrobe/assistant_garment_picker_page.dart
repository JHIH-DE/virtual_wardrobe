import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/sub_category_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../data/garment.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/buttons/bottom_action_button.dart';
import '../../widgets/common/buttons/garment_color_type_filter.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/garment/category_selector.dart';
import '../../widgets/garment/garment_card.dart';
import '../../widgets/garment/garment_grid.dart';

/// Picks the garments attached to a message: [initial] starts checked, and it
/// pops with the whole new pick, or null when left without confirming. Its
/// category, filter and scroll are its own, never My Closet's.
class AssistantGarmentPickerPage extends ConsumerStatefulWidget {
  final Set<int> initial;

  /// The most that can be checked at once.
  final int limit;

  const AssistantGarmentPickerPage({
    super.key,
    required this.initial,
    required this.limit,
  });

  @override
  ConsumerState<AssistantGarmentPickerPage> createState() =>
      _AssistantGarmentPickerPageState();
}

class _AssistantGarmentPickerPageState
    extends ConsumerState<AssistantGarmentPickerPage> {
  final _filter = GarmentColorTypeFilter();
  late final Set<int> _selected = {...widget.initial};
  GarmentCategory? _category;
  bool _popped = false;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.listenManual(garmentsProvider, (_, next) {
        if (isSettledAuthExpiry(next) && mounted) {
          AuthExpiredHandler.handle(context);
        }
      }, fireImmediately: true);
      ref.read(garmentsProvider.notifier).refreshIfNeeded();
    });
  }

  @override
  Widget build(BuildContext context) {
    final garmentsAsync = ref.watch(garmentsProvider);
    final all = garmentsAsync.value?.pickable ?? const <Garment>[];
    final categories = [
      for (final c in garmentCategoryOrder)
        if (all.any((g) => g.category == c)) c,
    ];
    final category = categories.contains(_category)
        ? _category
        : categories.firstOrNull;
    final pool = all.where((g) => g.category == category).toList();
    final selected = _selectedIn(all);
    final changed =
        garmentsAsync.hasValue && !setEquals(selected, widget.initial);
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      extendBody: true,
      appBar: AppToolBar(
        title: _l10n.navCloset,
        actions: [
          _filter.buildButton(
            _l10n,
            pool,
            onChanged: () => setState(() {}),
            typeLabelOf: readSubCategoryLabel(ref, context),
          ),
        ],
        bottom: category == null
            ? null
            : CategorySelector(
                categories: categories,
                selectedCategory: category,
                onSelected: (next) => setState(() {
                  _category = next;
                  _filter.reset();
                }),
              ),
      ),
      bottomNavigationBar: BottomActionButton(
        label: _l10n.assistantAttachDone(selected.length),
        onPressed: changed ? () => _confirm(all) : null,
      ),
      body: garmentsAsync.when(
        loading: () => const Center(child: AppSpinner()),
        error: (e, _) => ErrorStateWidget(
          error: e,
          onRetry: () => ref.read(garmentsProvider.notifier).refresh(),
        ),
        data: (_) => all.isEmpty
            ? EmptyStatePlaceholder(
                message: _l10n.noGarmentsInCloset,
                fillAvailableSpace: true,
              )
            : _buildGrid(_filter.apply(pool), all, confirmable: changed),
      ),
    );
  }

  /// What is checked, without garments that are no longer offered: they
  /// couldn't be seen or unchecked.
  Set<int> _selectedIn(List<Garment> all) =>
      _selected.intersection({for (final g in all) ?g.id});

  Widget _buildGrid(
    List<Garment> garments,
    List<Garment> all, {
    required bool confirmable,
  }) {
    return Builder(
      builder: (bodyContext) => GarmentGrid(
        padding: AppDimens.pageGridPadding.copyWith(
          bottom: confirmable
              ? BottomActionButton.scrollClearance(bodyContext)
              : 24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: garments.length,
        itemBuilder: (_, index) {
          final garment = garments[index];
          return GarmentCard(
            garment: garment,
            isSelected: _selected.contains(garment.id),
            onTap: () => _toggle(garment, _selectedIn(all)),
          );
        },
      ),
    );
  }

  void _toggle(Garment garment, Set<int> selected) {
    final id = garment.id;
    if (id == null) return;
    if (!selected.contains(id) && selected.length >= widget.limit) {
      showAppSnackBar(context, _l10n.assistantAttachmentLimitReached);
      return;
    }
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _confirm(List<Garment> all) {
    // A second tap during the pop would close the assistant too.
    if (_popped) return;
    _popped = true;
    final byId = {for (final g in all) g.id: g};
    Navigator.pop(context, [for (final id in _selected) ?byId[id]]);
  }
}
