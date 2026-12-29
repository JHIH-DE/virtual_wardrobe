import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/daily_outfit_pin.dart';
import '../../data/outfit.dart';
import '../services/daily_outfit_service.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../utils/debug_log.dart';
import 'retry_policy.dart';

/// A calendar month, the key of [outfitPinsProvider].
typedef PinMonth = ({int year, int month});

PinMonth pinMonthOf(DateTime date) => (year: date.year, month: date.month);

/// One month's pins by day (local midnight), past days included. Kept for
/// the session; changes go through [OutfitPinsNotifier.pinOutfit] /
/// [OutfitPinsNotifier.unpinOutfit] of the day's own month.
final outfitPinsProvider =
    AsyncNotifierProvider.family<
      OutfitPinsNotifier,
      Map<DateTime, DailyOutfitPin>,
      PinMonth
    >(OutfitPinsNotifier.new, retry: appRetryPolicy);

class OutfitPinsNotifier extends AsyncNotifier<Map<DateTime, DailyOutfitPin>> {
  OutfitPinsNotifier(this.month);

  final PinMonth month;

  static final StreamController<DailyOutfitPinChange> _pinChanges =
      StreamController<DailyOutfitPinChange>.broadcast();

  /// Every successful pin / unpin, with the re-ordered plan when that day
  /// had one (today's plan applies it).
  static Stream<DailyOutfitPinChange> get pinChanges => _pinChanges.stream;

  /// A day planned without this provider (by the assistant).
  static void announcePinnedElsewhere(DateTime date, int outfitId) {
    final day = DateTime(date.year, date.month, date.day);
    _pinChanges.add(
      DailyOutfitPinChange(
        date: day,
        pin: DailyOutfitPin(
          date: day,
          status: DailyPinStatus.applied,
          outfit: Outfit(id: outfitId, imageUrl: ''),
        ),
      ),
    );
  }

  // Same reasoning as DailyOutfitNotifier._generation: the instance outlives
  // a sign-in's invalidate, so work from an earlier build drops its result.
  int _generation = 0;

  // Bumped by every local change; a reload that started before one is
  // dropped, its reply may predate it.
  int _mutationCount = 0;

  // Latest request per day: an earlier one landing after it is ignored.
  final Map<DateTime, int> _daySequence = {};

  DateTime get _first => DateTime(month.year, month.month);
  DateTime get _last => DateTime(month.year, month.month + 1, 0);

  @override
  Future<Map<DateTime, DailyOutfitPin>> build() {
    final generation = _generation;
    // A deleted outfit takes its pins with it; a garment change can make a
    // pin unavailable or usable again.
    final links = OutfitService.garmentLinkChanges.listen(
      (_) => _reloadInBackground(generation),
    );
    final garments = GarmentService.garmentChanges.listen(
      (_) => _reloadInBackground(generation),
    );
    ref.onDispose(() {
      _generation++;
      _daySequence.clear();
      links.cancel();
      garments.cancel();
    });
    return _fetch();
  }

  Future<Map<DateTime, DailyOutfitPin>> _fetch() async {
    final pins = await DailyOutfitService().getPins(from: _first, to: _last);
    return {for (final p in pins) p.date: p};
  }

  /// Re-reads the month without dropping to loading; a failure keeps what
  /// is shown.
  Future<void> reloadPins() => _reload(_generation);

  void _reloadInBackground(int generation) {
    if (generation != _generation || !state.hasValue) return;
    unawaited(_reload(generation));
  }

  Future<void> _reload(int generation) async {
    final startedAt = _mutationCount;
    try {
      final fresh = await _fetch();
      if (generation != _generation || startedAt != _mutationCount) return;
      state = AsyncData(fresh);
    } catch (e) {
      debugLog('OutfitPinsNotifier: reload failed: $e');
    }
  }

  /// Pins [outfitId] to [date] (a day of [month]). Errors propagate.
  Future<DailyOutfitPinChange> pinOutfit(DateTime date, int outfitId) =>
      _change(date, (s) => s.pinOutfit(date: date, outfitId: outfitId));

  /// Removes [date]'s pin (a day of [month]). Errors propagate.
  Future<DailyOutfitPinChange> unpinOutfit(DateTime date) =>
      _change(date, (s) => s.unpinOutfit(date));

  Future<DailyOutfitPinChange> _change(
    DateTime date,
    Future<DailyOutfitPinChange> Function(DailyOutfitService) send,
  ) async {
    assert(pinMonthOf(date) == month, 'date outside this month');
    final day = DateTime(date.year, date.month, date.day);
    final generation = _generation;
    final sequence = _daySequence[day] = (_daySequence[day] ?? 0) + 1;
    final change = await send(DailyOutfitService());
    if (generation != _generation || _daySequence[day] != sequence) {
      return change;
    }
    _mutationCount++;
    final current = state.value;
    if (current != null) {
      final pin = change.pin;
      state = AsyncData({
        for (final e in current.entries)
          if (e.key != day) e.key: e.value,
        day: ?pin,
      });
    } else {
      // Still loading or failed: a full read shows the month correctly.
      unawaited(_reload(generation));
    }
    _pinChanges.add(change);
    return change;
  }
}
