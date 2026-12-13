import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/garment.dart';
import '../services/garment_service.dart';
import '../utils/signed_url.dart';
import 'list_refetch_guard.dart';
import 'retry_policy.dart';

final garmentsProvider = AsyncNotifierProvider<GarmentsNotifier, List<Garment>>(
  GarmentsNotifier.new,
  retry: appRetryPolicy,
);

class GarmentsNotifier extends AsyncNotifier<List<Garment>> {
  final _guard = ListRefetchGuard<Garment>();

  @override
  Future<List<Garment>> build() async {
    ref.onDispose(_guard.reset);
    final fresh = await _guard.load(GarmentService().getGarments);
    return fresh ?? state.value ?? const [];
  }

  /// True if any cached signed image URL has expired (or is about to).
  bool get isStale =>
      (state.value?.isNotEmpty ?? false) &&
      anySignedUrlExpired(state.value!.map((g) => g.imageUrl));

  Future<void> refreshIfNeeded() async {
    if (state.isLoading) return;
    if (!state.hasValue || state.value!.isEmpty || isStale) {
      await refresh();
    }
  }

  Future<void> refresh() =>
      _guard.refresh(GarmentService().getGarments, (s) => state = s);

  void _edit(List<Garment> Function(List<Garment>) edit) {
    state = AsyncData(_guard.edit(state.value ?? [], edit));
  }

  void addGarment(Garment garment) => _edit(
    (list) => [
      garment,
      ...list.where((g) => g.id == null || g.id != garment.id),
    ],
  );

  void updateGarment(Garment garment) => _edit(
    (list) => list.map((g) => g.id == garment.id ? garment : g).toList(),
  );

  void removeGarment(int garmentId) =>
      _edit((list) => list.where((g) => g.id != garmentId).toList());
}
