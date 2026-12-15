import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/garment.dart';
import '../../data/wardrobe_insights.dart';
import '../services/auth_handler.dart';
import '../services/base_service.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../services/wardrobe_insights_service.dart';
import 'retry_policy.dart';

/// Wardrobe Insights' Unstyled carousel, one list per category (null = All),
/// alive while it's on screen: a category left behind is dropped, so going
/// back starts from its first page. Never [garmentsProvider]'s data.
final unstyledGarmentsProvider = AsyncNotifierProvider.autoDispose
    .family<UnstyledGarmentsNotifier, UnstyledGarments, GarmentCategory?>(
      UnstyledGarmentsNotifier.new,
      retry: appRetryPolicy,
    );

class UnstyledGarments {
  final List<UnstyledGarment> items;

  /// The backend's count for the category, not [items]' length.
  final int total;

  /// Pages of [UnstyledGarmentsNotifier.pageSize] read so far; the next
  /// page's offset.
  final int loadedPages;
  final bool loadingMore;

  /// The last next-page read failed; the loaded items stay.
  final Object? loadMoreError;

  const UnstyledGarments({
    required this.items,
    required this.total,
    required this.loadedPages,
    this.loadingMore = false,
    this.loadMoreError,
  });

  bool get hasMore => loadedPages * UnstyledGarmentsNotifier.pageSize < total;

  UnstyledGarments _copyWith({bool? loadingMore, Object? loadMoreError}) =>
      UnstyledGarments(
        items: items,
        total: total,
        loadedPages: loadedPages,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: loadMoreError,
      );
}

class UnstyledGarmentsNotifier extends AsyncNotifier<UnstyledGarments> {
  UnstyledGarmentsNotifier(this.category);

  final GarmentCategory? category;

  static const int pageSize = 20;

  /// A reload re-reads what's loaded in one request, up to the backend's
  /// largest page; past that it keeps only this many pages.
  static const int maxReloadPages = 5;

  // Bumped when the build is disposed (left the screen, or a sign-in's
  // invalidate): nothing read under an older build is written.
  int _generation = 0;

  // Bumped when a reload starts: a next page read before it may sit at a
  // shifted offset, so it's dropped.
  int _epoch = 0;

  Future<void>? _reloading;
  bool _again = false;
  bool _loadingMore = false;
  bool _stale = false;

  @override
  Future<UnstyledGarments> build() {
    final generation = _generation;
    void changed(Object? _) => _reloadInBackground(generation);
    final subscriptions = [
      GarmentService.garmentAdditions.listen(changed),
      GarmentService.garmentChanges.listen(changed),
      GarmentService.garmentImageChanges.listen(changed),
      OutfitService.garmentLinkChanges.listen(changed),
    ];
    ref.onDispose(() {
      _generation++;
      _reloading = null;
      _again = false;
      _loadingMore = false;
      _stale = false;
      for (final s in subscriptions) {
        s.cancel();
      }
    });
    return _read(1);
  }

  Future<UnstyledGarments> _read(int pages) async {
    final page = await WardrobeInsightsService().getUnstyled(
      category: category,
      size: pages * pageSize,
    );
    return UnstyledGarments(
      items: _distinct(page.items),
      total: page.total,
      loadedPages: pages,
    );
  }

  /// The next page, when there is one. A failure stays on the list
  /// ([UnstyledGarments.loadMoreError]) and isn't retried until [retry].
  Future<void> loadMore({bool retry = false}) async {
    final current = state.value;
    if (current == null || state.isLoading || state.hasError) return;
    if (_loadingMore || _reloading != null || !current.hasMore) return;
    if (current.loadMoreError != null && !retry) return;
    final generation = _generation;
    final epoch = _epoch;
    _loadingMore = true;
    state = AsyncData(current._copyWith(loadingMore: true));
    try {
      final page = await WardrobeInsightsService().getUnstyled(
        category: category,
        page: current.loadedPages + 1,
        size: pageSize,
      );
      if (generation != _generation || epoch != _epoch) return;
      final latest = state.value ?? current;
      final seen = {for (final g in latest.items) g.id};
      state = AsyncData(
        UnstyledGarments(
          items: [...latest.items, ...page.items.where((g) => seen.add(g.id))],
          total: page.total,
          loadedPages: latest.loadedPages + 1,
        ),
      );
    } on SessionChangedException {
      return;
    } on AuthExpiredException catch (e, st) {
      if (generation == _generation) state = AsyncError(e, st);
    } catch (e) {
      if (generation != _generation || epoch != _epoch) return;
      final latest = state.value ?? current;
      state = AsyncData(latest._copyWith(loadingMore: false, loadMoreError: e));
    } finally {
      if (generation == _generation && epoch == _epoch) _loadingMore = false;
    }
  }

  /// Pull to refresh: the list stays while it runs. Completes with the
  /// read's error when it failed, except an ended session.
  Future<void> refresh() => _reload(_generation);

  /// For the page coming back into view after a background reload failed.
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
    try {
      await future;
    } catch (_) {}
    Object? failure;
    StackTrace? failureTrace;
    while (_again && generation == _generation) {
      _again = false;
      _epoch++;
      _loadingMore = false;
      final pages = math.min(
        math.max(state.value?.loadedPages ?? 1, 1),
        maxReloadPages,
      );
      try {
        final next = await _read(pages);
        if (generation != _generation) return;
        state = AsyncData(next);
        _stale = false;
        failure = null;
      } on SessionChangedException {
        return;
      } on AuthExpiredException catch (e, st) {
        if (generation != _generation) return;
        state = AsyncError(e, st);
        return;
      } catch (e, st) {
        if (generation != _generation) return;
        _stale = true;
        failure = e;
        failureTrace = st;
        // A loadMore spinner the reload cancelled mustn't stay on.
        final current = state.value;
        if (current != null && current.loadingMore) {
          state = AsyncData(current._copyWith(loadingMore: false));
        }
      }
    }
    if (failure != null) Error.throwWithStackTrace(failure, failureTrace!);
  }

  static List<UnstyledGarment> _distinct(List<UnstyledGarment> items) {
    final seen = <int>{};
    return [
      for (final g in items)
        if (seen.add(g.id)) g,
    ];
  }
}
