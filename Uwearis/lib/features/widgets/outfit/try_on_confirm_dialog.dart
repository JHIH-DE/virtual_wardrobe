import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/backgrounds_provider.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/background_option.dart';
import '../common/overlays/app_dialog.dart';
import 'outfit_background_field.dart';

/// What [showTryOnConfirmDialog] confirmed. [backgroundId] is null only when
/// the background list never loaded: the backend then keeps the outfit's own.
typedef TryOnConfirmation = ({int? backgroundId});

/// Confirms a paid try-on of an existing outfit (Outfit Details' Generate /
/// Regenerate Try-On) with a Background row that opens
/// [showBackgroundPickerSheet]. Starts on [initialBackgroundId] (the
/// outfit's own) when it's still listed, else the Fitting Room default.
/// Null when cancelled.
Future<TryOnConfirmation?> showTryOnConfirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  required int? initialBackgroundId,
}) {
  return showDialog<TryOnConfirmation>(
    context: context,
    builder: (_) => _TryOnConfirmDialog(
      title: title,
      body: body,
      confirmLabel: confirmLabel,
      initialBackgroundId: initialBackgroundId,
    ),
  );
}

class _TryOnConfirmDialog extends ConsumerStatefulWidget {
  final String title;
  final String body;
  final String confirmLabel;
  final int? initialBackgroundId;

  const _TryOnConfirmDialog({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.initialBackgroundId,
  });

  @override
  ConsumerState<_TryOnConfirmDialog> createState() =>
      _TryOnConfirmDialogState();
}

class _TryOnConfirmDialogState extends ConsumerState<_TryOnConfirmDialog> {
  int? _pickedId;
  bool _isPickerOpen = false;

  FutureProvider<List<BackgroundOption>> get _source => backgroundsFor(context);

  BackgroundOption? _shownIn(List<BackgroundOption> list) {
    BackgroundOption? byId(int? id) =>
        id == null ? null : list.where((b) => b.id == id).firstOrNull;
    return byId(_pickedId) ??
        byId(widget.initialBackgroundId) ??
        defaultBackground(list);
  }

  Future<void> _openPicker(List<BackgroundOption> list) async {
    if (_isPickerOpen) return;
    _isPickerOpen = true;
    try {
      final picked = await showBackgroundPickerSheet(
        context,
        options: list,
        selectedId: _shownIn(list)?.id,
        onRefreshImageUrl: _refreshImageUrl,
      );
      if (picked == null || !mounted) return;
      setState(() => _pickedId = picked.id);
    } finally {
      _isPickerOpen = false;
    }
  }

  Future<String?> _refreshImageUrl(BackgroundOption background) async {
    try {
      final list = await ref.refresh(_source.future);
      return list.where((b) => b.id == background.id).firstOrNull?.imageUrl;
    } catch (e) {
      debugLog('TryOnConfirmDialog._refreshImageUrl failed: $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final backgrounds = ref.watch(_source);
    final list = backgrounds.value;
    final shown = list == null ? null : _shownIn(list);
    return AppDialog(
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.body,
            textAlign: TextAlign.center,
            style: AppTextStyle.medium16,
          ),
          const SizedBox(height: 16),
          OutfitBackgroundField(
            selected: shown,
            isLoading: backgrounds.isLoading,
            onTap: list != null && list.isNotEmpty
                ? () => _openPicker(list)
                : backgrounds.hasError && !backgrounds.isLoading
                // A failed list loads again; the row shows its spinner.
                ? () => ref.invalidate(_source)
                : null,
          ),
        ],
      ),
      primaryLabel: widget.confirmLabel,
      onPrimary: () =>
          Navigator.pop<TryOnConfirmation>(context, (backgroundId: shown?.id)),
    );
  }
}
