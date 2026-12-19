import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../data/daily_outfit_pin.dart';
import '../../data/outfit.dart';
import '../../data/outfit_group.dart';
import '../../data/outfit_temperature_band.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../services/profile_service.dart';
import '../utils/signed_url.dart';
import 'list_refetch_guard.dart';
import 'outfit_pins_provider.dart';
import 'retry_policy.dart';

final outfitsProvider =
    AsyncNotifierProvider<OutfitsNotifier, List<OutfitGroup>>(
      OutfitsNotifier.new,
      retry: appRetryPolicy,
    );

/// One representative per group, in [groups]' order: its cover.
List<Outfit> outfitGroupCovers(List<OutfitGroup> groups) => [
  for (final g in groups) ?g.cover,
];

/// Feedback for OutfitsPage to show once navigation lands back there — the
/// details page that caused it has already popped itself away.
enum OutfitFeedbackKind { saved, deleted }

final outfitFeedbackProvider = StateProvider<OutfitFeedbackKind?>(
  (ref) => null,
);

/// [outfit]'s group in [groups], if listed.
OutfitGroup? groupOf(Outfit outfit, List<OutfitGroup>? groups) {
  for (final g in groups ?? const <OutfitGroup>[]) {
    if (g.groupId == outfit.groupId) return g;
  }
  return null;
}

/// The group in [groups] listing the version [outfitId], if any.
OutfitGroup? groupWithOutfit(List<OutfitGroup>? groups, int outfitId) {
  for (final g in groups ?? const <OutfitGroup>[]) {
    if (g.versions.any((o) => o.id == outfitId)) return g;
  }
  return null;
}

class OutfitsNotifier extends AsyncNotifier<List<OutfitGroup>> {
  final _guard = ListRefetchGuard<OutfitGroup>();

  // `general` groups only (getAllOutfitGroups' default type). The sort is
  // pinned rather than left to the backend default: Outfits lists the
  // newest group first.
  static Future<List<OutfitGroup>> _fetch() =>
      OutfitService().getAllOutfitGroups(sort: 'created_at_desc');

  @override
  Future<List<OutfitGroup>> build() async {
    // The backend recalculates the suitable temperature of every outfit
    // wearing an edited garment.
    final garments = GarmentService.garmentChanges.listen((garmentId) {
      final wears = state.value?.any(
        (g) => g.versions.any((o) => o.garmentIds.contains(garmentId)),
      );
      if (wears ?? false) refresh();
    });
    // Every outfit's temperature_bands follow the offset.
    final offsets = ProfileService.temperatureOffsetChanges.listen((_) {
      OutfitService().clearGroupCache();
      refresh();
    });
    // Outfit Details' "Planned" dates; the group cache holds them too.
    final pins = OutfitPinsNotifier.pinChanges.listen((change) {
      OutfitService().clearGroupCache();
      if (!state.hasValue) return;
      _edit(
        (list) => [
          for (final g in list)
            g.copyWith(
              versions: [for (final o in g.versions) o.withPinChange(change)],
            ),
        ],
      );
    });
    ref.onDispose(() {
      garments.cancel();
      offsets.cancel();
      pins.cancel();
      _guard.reset();
    });
    final fresh = await _guard.load(_fetch);
    return fresh ?? state.value ?? const [];
  }

  /// True if any cached signed image URL has expired (or is about to).
  bool get isStale =>
      (state.value?.isNotEmpty ?? false) &&
      anySignedUrlExpired(
        state.value!.expand((g) => g.versions).map((o) => o.imageUrl),
      );

  Future<void> refreshIfNeeded() async {
    if (state.isLoading) return;
    if (!state.hasValue || state.value!.isEmpty || isStale) {
      await refresh();
    }
  }

  Future<void> refresh() => _guard.refresh(_fetch, (s) => state = s);

  /// With nothing loaded, an edit on an empty list would pass for the whole
  /// list (and `refreshIfNeeded` would keep it): a fetch in flight replays
  /// the edit instead, and a failed load re-fetches.
  void _edit(List<OutfitGroup> Function(List<OutfitGroup>) edit) {
    if (state.hasValue) {
      state = AsyncData(_guard.edit(state.value!, edit));
    } else if (state.isLoading) {
      _guard.edit(const [], edit);
    } else {
      unawaited(refresh());
    }
  }

  void removeGroup(int groupId) =>
      _edit((list) => list.where((g) => g.groupId != groupId).toList());

  /// Drops one version; a group left without any goes too.
  void removeOutfitVersion(int outfitId) => _edit(
    (list) => [
      for (final g in list)
        if (!g.versions.any((o) => o.id == outfitId))
          g
        else if (g.versions.length > 1)
          g.copyWith(
            versions: g.versions.where((o) => o.id != outfitId).toList(),
          ),
    ],
  );

  /// [outfitId] now lives in [target], the move's reply. A source left with
  /// no versions goes (the move deleted it); a new [target] goes first,
  /// being the newest group.
  void moveOutfitVersion(int outfitId, OutfitGroup target) => _edit((list) {
    final next = [
      for (final g in list)
        if (g.groupId == target.groupId)
          target
        else if (!g.versions.any((o) => o.id == outfitId))
          g
        else if (g.versions.length > 1)
          g.copyWith(
            versions: g.versions.where((o) => o.id != outfitId).toList(),
          ),
    ];
    if (!next.any((g) => g.groupId == target.groupId)) next.insert(0, target);
    return next;
  });

  /// [group] as a reply returned it: replaces the listed copy, or goes
  /// first when new (the newest group).
  void upsertOutfitGroup(OutfitGroup group) => _edit((list) {
    final next = [for (final g in list) g.groupId == group.groupId ? group : g];
    if (!next.any((g) => g.groupId == group.groupId)) next.insert(0, group);
    return next;
  });

  // Field-level, not a whole-Outfit replace: callers hold copies from other
  // endpoints (a group's versions, today's plan), maybe with an older signed
  // image URL than a refresh's reply the edit is replayed onto.
  void updateOutfitTags(
    int outfitId, {
    required List<String> style,
    required OutfitTemperature suitableTemperature,
    Set<OutfitTemperatureBand>? temperatureBands,
  }) => _editOutfit(
    outfitId,
    (o) => o.copyWith(
      style: style,
      suitableTemperature: suitableTemperature,
      temperatureBands: temperatureBands,
    ),
  );

  void _editOutfit(int outfitId, Outfit Function(Outfit) update) => _edit(
    (list) => [
      for (final g in list)
        g.versions.any((o) => o.id == outfitId)
            ? g.copyWith(
                versions: [
                  for (final o in g.versions) o.id == outfitId ? update(o) : o,
                ],
              )
            : g,
    ],
  );

  void updateGroupName(int groupId, {required String name}) => _edit(
    (list) => [
      for (final g in list) g.groupId == groupId ? g.copyWith(name: name) : g,
    ],
  );
}
