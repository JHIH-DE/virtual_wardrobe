import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/garment.dart';
import '../../data/trip_outfit.dart';
import '../services/trip_service.dart';
import 'retry_policy.dart';

/// One trip's outfit collection plus its packed suitcase. Kept for the whole
/// session, so only a trip's first visit waits on the network. Pages write
/// changes back through the mutation methods instead of re-fetching on return.
final tripDetailProvider =
    AsyncNotifierProvider.family<TripDetailNotifier, TripOutfitCollection, int>(
      TripDetailNotifier.new,
      retry: appRetryPolicy,
    );

class TripDetailNotifier extends AsyncNotifier<TripOutfitCollection> {
  TripDetailNotifier(this.tripId);

  final int tripId;

  static final StreamController<int> _collectionChanges =
      StreamController<int>.broadcast();

  /// The id of a trip whose outfits changed (edited, removed, re-rendered,
  /// or the trip itself deleted); Today's plan may hold one of them.
  static Stream<int> get collectionChanges => _collectionChanges.stream;

  /// For a change made outside any notifier, e.g. the trip was deleted.
  static void announceCollectionChanged(int tripId) =>
      _collectionChanges.add(tripId);

  // Bumped by every local mutation. A reload that started before one is
  // dropped — its response may predate that change and would overwrite it.
  int _mutationCount = 0;

  @override
  Future<TripOutfitCollection> build() => TripService().syncTripOutfits(tripId);

  TripOutfitCollection get _current =>
      state.value ?? const TripOutfitCollection();

  void _mutate(TripOutfitCollection updated) {
    _mutationCount++;
    state = AsyncData(updated);
  }

  /// Re-fetches in place. Unlike a `refresh()` this never drops to
  /// [AsyncLoading] (the pages keep showing what they have), and errors
  /// propagate to the caller instead of replacing the cached data.
  /// [syncSavedOutfits] after a suitcase or itinerary change, so saved
  /// outfits that now fit get added; a plain re-read doesn't add any.
  /// After [TripAiOutcomeUnknown]: re-reads like [reloadTripDetail], and
  /// when the trip now has an AI outfit that wasn't in [before], that run
  /// landed, so its kept key goes and the next tap of [mode] is a new run
  /// rather than a replay of its counts. Saved outfits a sync adds prove
  /// nothing. Errors propagate.
  Future<void> reloadAfterUnknownGenerate(
    TripOutfitGenerateMode mode, {
    required Set<int> before,
    bool syncSavedOutfits = false,
  }) async {
    await reloadTripDetail(syncSavedOutfits: syncSavedOutfits);
    final landed = _current.outfits.any(
      (o) => o.source == TripOutfitSource.suggested && !before.contains(o.id),
    );
    if (landed) await TripService().forgetLandedTripOutfits(tripId, mode);
  }

  Future<void> reloadTripDetail({bool syncSavedOutfits = false}) async {
    final startedAt = _mutationCount;
    final fresh = syncSavedOutfits
        ? await TripService().syncTripOutfits(tripId)
        : await TripService().getTripOutfits(tripId);
    if (startedAt != _mutationCount) return;
    final before = {for (final o in _current.outfits) o.id};
    state = AsyncData(fresh);
    // Outfits added or gone elsewhere (another device, a backend refresh).
    final after = {for (final o in fresh.outfits) o.id};
    if (before.length != after.length || !before.containsAll(after)) {
      _collectionChanges.add(tripId);
    }
  }

  /// Re-fetches and returns whatever suitcase is current afterward.
  Future<List<Garment>> reloadSuitcase() async {
    await reloadTripDetail();
    return _current.suitcase;
  }

  /// Applies a collection endpoint's response, which is always the whole
  /// collection.
  void setCollection(TripOutfitCollection collection) {
    _mutate(collection);
    _collectionChanges.add(tripId);
  }

  /// Replaces the suitcase with what the caller just committed. Missing
  /// garments are derived from it, so outfits need no patching.
  void setSuitcase(List<Garment> suitcase) {
    _mutate(_current.copyWith(suitcase: List.unmodifiable(suitcase)));
  }

  void addSuitcaseGarments(List<Garment> garments) {
    final ids = _current.suitcaseIds;
    setSuitcase([
      ..._current.suitcase,
      for (final g in garments)
        if (g.id != null && !ids.contains(g.id)) g,
    ]);
  }

  /// Drops an outfit the backend says is gone (removed elsewhere), without
  /// waiting for a re-read.
  void removeTripOutfit(int tripOutfitId) {
    _mutate(
      _current.copyWith(
        outfits: List.unmodifiable(
          _current.outfits.where((o) => o.id != tripOutfitId),
        ),
      ),
    );
    _collectionChanges.add(tripId);
  }

  void removeSuitcaseGarment(int garmentId) {
    setSuitcase(_current.suitcase.where((g) => g.id != garmentId).toList());
  }
}
