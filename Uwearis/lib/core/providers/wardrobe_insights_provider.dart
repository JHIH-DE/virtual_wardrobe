import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/wardrobe_insights.dart';
import '../services/auth_handler.dart';
import '../services/base_service.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../services/wardrobe_insights_service.dart';
import 'retry_policy.dart';

/// Wardrobe Insights' counts, alive while its page is. Re-read in the
/// background after anything that can change them: a garment saved, edited
/// (colour, category, ownership), hidden, deleted or restored, and an outfit
/// gaining or losing garments (a render landing, a Manual outfit, a version
/// moved or deleted). A re-render in place changes no count and is ignored.
final wardrobeInsightsProvider =
    AsyncNotifierProvider.autoDispose<
      WardrobeInsightsNotifier,
      WardrobeInsights
    >(WardrobeInsightsNotifier.new, retry: appRetryPolicy);

class WardrobeInsightsNotifier extends AsyncNotifier<WardrobeInsights> {
  // Bumped when a build is disposed (page closed, or a sign-in's
  // invalidate): a reload begun under an older build writes nothing.
  int _generation = 0;

  // One reload runs at a time; requests made meanwhile set [_again] and
  // are served by one more read once it ends, so a burst of changes costs
  // at most two reads and an older reply can't land after a newer one.
  Future<void>? _reloading;
  bool _again = false;

  // The last background reload failed: the counts on screen may be behind.
  bool _stale = false;

  @override
  Future<WardrobeInsights> build() {
    final generation = _generation;
    void changed(Object? _) => _reloadInBackground(generation);
    final subscriptions = [
      GarmentService.garmentAdditions.listen(changed),
      GarmentService.garmentChanges.listen(changed),
      OutfitService.garmentLinkChanges.listen(changed),
    ];
    ref.onDispose(() {
      _generation++;
      _reloading = null;
      _again = false;
      _stale = false;
      for (final s in subscriptions) {
        s.cancel();
      }
    });
    return WardrobeInsightsService().getInsights();
  }

  /// Pull to refresh: the counts stay on screen while it runs. Completes
  /// with the read's error when it failed (the counts are kept), except an
  /// ended session, which is nobody's error here.
  Future<void> refresh() => _reload(_generation);

  /// Re-reads when the last background reload failed — for the page coming
  /// back into view.
  void refreshIfStale() {
    if (_stale) _reloadInBackground(_generation);
  }

  void _reloadInBackground(int generation) {
    _reload(generation).catchError((Object _) {});
  }

  Future<void> _reload(int generation) {
    if (generation != _generation) return Future.value();
    _again = true;
    return _reloading ??= _readUntilCurrent(generation).whenComplete(() {
      if (generation == _generation) _reloading = null;
    });
  }

  Future<void> _readUntilCurrent(int generation) async {
    // A read sent while the first build's is in flight could land first
    // and then be overwritten by the older one.
    try {
      await future;
    } catch (_) {}
    Object? failure;
    StackTrace? failureTrace;
    while (_again && generation == _generation) {
      _again = false;
      try {
        final next = await WardrobeInsightsService().getInsights();
        if (generation != _generation) return;
        state = AsyncData(next);
        _stale = false;
        failure = null;
      } on SessionChangedException {
        return;
      } on AuthExpiredException catch (e, st) {
        if (generation != _generation) return;
        // Routed to the page's auth listener; the session is ending anyway.
        state = AsyncError(e, st);
        return;
      } catch (e, st) {
        if (generation != _generation) return;
        _stale = true;
        failure = e;
        failureTrace = st;
      }
    }
    if (failure != null) Error.throwWithStackTrace(failure, failureTrace!);
  }
}
