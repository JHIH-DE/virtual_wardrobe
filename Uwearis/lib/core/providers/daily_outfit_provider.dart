import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../data/daily_outfit_plan.dart';
import '../../data/outfit.dart';
import '../../data/outfit_group.dart';
import '../../data/temperature_fit.dart';
import '../services/api_exception.dart';
import '../services/auth_handler.dart';
import '../services/daily_outfit_service.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../services/profile_service.dart';
import '../utils/debug_log.dart';
import '../utils/signed_url.dart';
import 'outfit_pins_provider.dart';
import 'outfits_provider.dart';
import 'retry_policy.dart';
import 'trip_detail_provider.dart';
import 'weather_provider.dart';

/// Today's daily outfit options: 1 to `1 +`
/// [DailyOutfitNotifier.alternativesPerDay] of the user's own outfits, never
/// padded. A day with no plan gets one generated on first read; empty means
/// none suits the day ([DailyOutfitPlan.shortage] says why, when known).
final dailyOutfitProvider =
    AsyncNotifierProvider<DailyOutfitNotifier, DailyOutfitPlan>(
      DailyOutfitNotifier.new,
      retry: appRetryPolicy,
    );

class DailyOutfitNotifier extends AsyncNotifier<DailyOutfitPlan> {
  static const alternativesPerDay = 2;

  /// Today's clock; a test may set it.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  /// Day + candidate set the last generate for a day without a plan failed
  /// for, how, and the reason a refusal gave. [_fetch] answers from it
  /// instead of generating again for the same inputs; only a pull to
  /// refresh retries a [_GenerateOutcome.transient] one.
  ({String attempt, _GenerateOutcome outcome, DailyOutfitShortage? shortage})?
  _refused;

  // Riverpod keeps this notifier across invalidate (a sign-in) and `ref` is
  // always the newest build's: a reply to an earlier generation would land
  // in the next account's state, and its `ref.read(outfitsProvider)` would
  // read that account's outfits. Bumped on every dispose/rebuild; work from
  // another generation stops at its next await.
  int _generation = 0;

  bool _isCurrent(int generation) => generation == _generation;

  // One read loop per generation: the build's fetch, then any passes that
  // events or refresh() queued. [_loopFor] is the generation that owns the
  // running loop (an older one's neither blocks nor, finishing, frees a
  // newer one's); [_loopDone] completes when that loop ends.
  int? _loopFor;
  Completer<void>? _loopDone;

  // Bumped by [_revalidate] (in this generation), so a generate that was
  // refused while what it judged changed doesn't record that stale refusal
  // in [_refused].
  int _inputsEpoch = 0;

  // Set by [_revalidate]: the next pass may re-pick (generate over) a plan
  // read back short of options or with a near one, since what changed may
  // now give it a better one. A plain re-read (refresh, image, trip) never
  // re-picks: GET only re-judges the stored options, it doesn't re-rank.
  bool _repickPending = false;

  // Re-picks the backend asked for (`refresh_required`) this generation has
  // already sent, by `day|refresh_context`, with how each ended. One
  // automatic generate per context: one that was refused or failed isn't
  // retried until the context changes or something it judged does
  // ([_revalidate]); a pull to refresh retries a transient failure only. A
  // missing context counts as one per day.
  final Map<String, _Attempt> _refreshAttempts = {};

  // A pull to refresh asked to retry transient failures; the next pass
  // forgets them first (so a failure still landing from the pass running
  // now is retried too).
  bool _retryTransientPending = false;

  // When this generation last sent today's GET; a weather reading soon
  // after it has nothing newer to show.
  DateTime? _lastReadAt;

  /// How long after today's last GET a new weather reading re-reads it. The
  /// backend re-judges the plan against its own forecast on every GET.
  @visibleForTesting
  static Duration weatherRecheckInterval = const Duration(minutes: 15);

  // outfitsProvider's candidates as last seen: completed outfits with an
  // image, id → image cache key. Only the group cards — versions change
  // through OutfitService's events instead. Null until first seen.
  Map<int, String?>? _candidates;
  // A change (or refresh()) that arrived mid-pass; that pass may have read
  // the server before it, so one more pass runs afterwards — any number of
  // them meanwhile share it.
  bool _resyncPending = false;

  /// One favorite request per outfit at a time: overlapping ones could land
  /// out of order, and a failed one's rollback would undo the other.
  final Set<int> _favoriteInFlight = {};

  @override
  Future<DailyOutfitPlan> build() {
    final generation = _generation;
    // Re-read today's plan only for a change that can alter it: the
    // candidates (an outfit added or gone, a card re-rendered), any version
    // added / landed / deleted, or an outfit in the plan re-rendered. Not a
    // favorite, tag, name or re-signed URL — and not the outfits' first load,
    // which this build's own fetch already covers.
    _candidates = _candidatesOf(ref.read(outfitsProvider).value);
    ref.listen(outfitsProvider, (_, next) {
      if (!next.hasValue || next.isLoading) return;
      final previous = _candidates;
      final candidates = _candidatesOf(next.value)!;
      _candidates = candidates;
      if (previous == null) return;
      switch (_candidatesChange(previous, candidates)) {
        case _CandidatesChange.none:
          break;
        case _CandidatesChange.reread:
          _requestSync(generation);
        case _CandidatesChange.mutation:
          _revalidate(generation);
      }
    });
    // A new version needn't change the cards [_refused] is keyed by, yet
    // the backend's candidates grew; let generate try again.
    final links = OutfitService.garmentLinkChanges.listen(
      (_) => _revalidate(generation),
    );
    // A new suitable temperature (an outfit's own, recalculated from an
    // edited garment, or judged against another offset) can change which
    // options suit today; the backend re-judges them on read.
    final temperatures = OutfitService.outfitTemperatureChanges.listen((id) {
      if (_affectsPlan((o) => o.id == id)) _revalidate(generation);
    });
    final garments = GarmentService.garmentChanges.listen((id) {
      if (_affectsPlan((o) => o.garmentIds.contains(id))) {
        _revalidate(generation);
      }
    });
    final offsets = ProfileService.temperatureOffsetChanges.listen(
      (_) => _revalidate(generation),
    );
    final images = OutfitService.outfitImageChanges.listen((outfitId) {
      if (!_isCurrent(generation)) return;
      if (state.value?.any((o) => o.id == outfitId) ?? false) {
        _requestSync(generation);
      }
    });
    // Only a sign that time has passed: the backend judges today against its
    // own forecast for the plan's place, which may not be this reading's.
    final weather = WeatherNotifier.freshReadings.listen((_) {
      if (!_isCurrent(generation)) return;
      final last = _lastReadAt;
      if (last != null && now().difference(last) < weatherRecheckInterval) {
        return;
      }
      _requestSync(generation);
    });
    final trips = TripDetailNotifier.collectionChanges.listen((tripId) {
      if (!_isCurrent(generation)) return;
      if (state.value?.any((o) => o.tripPlanId == tripId) ?? false) {
        _requestSync(generation);
      }
    });
    // A pin change for today: apply the re-ordered plan its reply carried,
    // or, when today had none yet, generate again (the pin gives it at
    // least one option, so an earlier refusal no longer holds).
    final pins = OutfitPinsNotifier.pinChanges.listen((change) {
      if (!_isCurrent(generation) || !_isSameDay(change.date, now())) return;
      final plan = change.dailyOutfit;
      // An empty or stale reply (e.g. the unpinned outfit was the only one,
      // and outside) goes through the read loop, which generates or
      // re-picks.
      if (plan == null || plan.isEmpty || plan.refreshRequired) {
        _revalidate(generation);
        return;
      }
      // A pass running now may have read before the change: one more
      // follows it.
      if (_loopFor == generation) _resyncPending = true;
      state = AsyncData(plan);
    });
    ref.onDispose(() {
      _generation++;
      _loopFor = null;
      _loopDone = null;
      _resyncPending = false;
      _inputsEpoch = 0;
      _repickPending = false;
      _refused = null;
      _refreshAttempts.clear();
      _retryTransientPending = false;
      _lastReadAt = null;
      _candidates = null;
      links.cancel();
      weather.cancel();
      temperatures.cancel();
      garments.cancel();
      offsets.cancel();
      images.cancel();
      trips.cancel();
      pins.cancel();
    });
    // The build's fetch is the loop's first pass.
    _loopFor = generation;
    final done = _loopDone = Completer<void>();
    return _buildPass(generation, done);
  }

  Future<DailyOutfitPlan> _buildPass(
    int generation,
    Completer<void> done,
  ) async {
    try {
      return await _fetch(generation);
    } finally {
      if (_isCurrent(generation) && _resyncPending) {
        // Queued during the build: run once its value is in state, still
        // owning the loop so nothing starts a parallel pass meanwhile.
        Future(() => _drain(generation, done));
      } else {
        if (_loopFor == generation) {
          _loopFor = null;
          _loopDone = null;
        }
        done.complete();
      }
    }
  }

  /// Today's plan, generating one if there's none (or none of its options
  /// suits the day any more). Stops (empty) as soon as [generation] is gone,
  /// so it never reads the next account's outfits or generates for it;
  /// callers drop the result then too. At most one generate per day and
  /// candidate set: a refusal is answered from [_refused] until something it
  /// judged changes ([_revalidate]). After such a change an improvable plan
  /// is re-picked once ([_repick]).
  Future<DailyOutfitPlan> _fetch(int generation) async {
    if (_retryTransientPending) {
      _retryTransientPending = false;
      _refreshAttempts.removeWhere(
        (_, a) => a.outcome == _GenerateOutcome.transient,
      );
      if (_refused?.outcome == _GenerateOutcome.transient) _refused = null;
    }
    final date = now();
    final plan = await _fetchDay(generation, date);
    // Midnight passed while it ran, so this is the previous day's plan: one
    // more pass reads the new day, and [_drain] won't write this one.
    if (_isCurrent(generation) && !_isSameDay(now(), date)) {
      _resyncPending = true;
    }
    return plan;
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<DailyOutfitPlan> _fetchDay(int generation, DateTime date) async {
    final repick = _repickPending;
    _repickPending = false;
    final today = DateFormat('yyyy-MM-dd').format(date);
    final service = DailyOutfitService();
    _lastReadAt = now();
    final picked = await service.getDailyOutfit(today);
    if (!_isCurrent(generation)) return DailyOutfitPlan.empty;
    // Before the empty-plan path: a plan emptied by the weather is still
    // bound by its context, not by [_refused].
    if (picked != null && picked.refreshRequired) {
      return _refreshPlan(service, date, today, generation, picked);
    }
    if (picked != null && picked.isNotEmpty) {
      return repick && _isImprovable(picked)
          ? _repick(service, date, generation, picked)
          : picked;
    }

    // Same candidates the backend picks from: completed outfits, a Manual
    // one without a try-on included.
    final outfits = outfitGroupCovers(await ref.read(outfitsProvider.future));
    if (!_isCurrent(generation)) return DailyOutfitPlan.empty;
    final candidateIds =
        outfits.where((o) => o.status == 'completed').map((o) => o.id).toList()
          ..sort();
    if (candidateIds.isEmpty) return DailyOutfitPlan.empty;
    final attempt = '$today|${candidateIds.join(',')}';
    final refused = _refused;
    if (refused != null && refused.attempt == attempt) {
      return DailyOutfitPlan(const [], shortage: refused.shortage);
    }

    final inputsEpoch = _inputsEpoch;
    try {
      return await _generate(service, date, generation);
    } on AuthExpiredException {
      rethrow;
    } catch (e) {
      debugLog('DailyOutfitNotifier: generate failed: $e');
      final outcome = _outcomeOf(e);
      final shortage = outcome == _GenerateOutcome.rejected
          ? DailyOutfitShortage.fromParams((e as ApiException).params)
          : null;
      // Not if what it judged changed meanwhile: the failure predates it,
      // and the pass that change queued must be free to try again.
      if (outcome != null &&
          _isCurrent(generation) &&
          inputsEpoch == _inputsEpoch) {
        _refused = (attempt: attempt, outcome: outcome, shortage: shortage);
      }
      return DailyOutfitPlan(const [], shortage: shortage);
    }
  }

  /// How a failed generate ended; see [_GenerateOutcome]. Null for an
  /// authorization error (401 / 403), handled as before: not guarded.
  static _GenerateOutcome? _outcomeOf(Object e) {
    if (e is ApiException && (e.statusCode == 401 || e.statusCode == 403)) {
      return null;
    }
    if (_isInsufficientOutfitData(e)) return _GenerateOutcome.rejected;
    if (e is TimeoutException ||
        e is SocketException ||
        e is http.ClientException) {
      return _GenerateOutcome.transient;
    }
    if (e is ApiException && e.statusCode >= 500) {
      return _GenerateOutcome.transient;
    }
    return _GenerateOutcome.terminal;
  }

  /// Takes as many options as suit the day. A backend that predates
  /// `allow_partial` refuses anything short of all of them without saying
  /// why (no `params.reason`); it gets a primary-only request instead.
  Future<DailyOutfitPlan> _generate(
    DailyOutfitService service,
    DateTime date,
    int generation,
  ) async {
    try {
      return await service.generate(
        date: date,
        alternativesPerDay: alternativesPerDay,
        allowPartial: true,
      );
    } catch (e) {
      if (!_isInsufficientOutfitData(e) ||
          DailyOutfitShortage.fromParams((e as ApiException).params) != null) {
        rethrow;
      }
      // The fallback is a second request; not for a generation that's gone.
      if (!_isCurrent(generation)) return DailyOutfitPlan.empty;
      return await service.generate(date: date);
    }
  }

  /// The re-pick the backend asked for: once per context, showing [picked]'s
  /// still-valid options meanwhile and keeping them if it fails.
  Future<DailyOutfitPlan> _refreshPlan(
    DailyOutfitService service,
    DateTime date,
    String today,
    int generation,
    DailyOutfitPlan picked,
  ) async {
    final key = '$today|${picked.refreshContext ?? ''}';
    final attempted = _refreshAttempts[key];
    if (attempted != null) {
      return picked.isEmpty ? picked.withShortage(attempted.shortage) : picked;
    }
    // Recorded before sending, so a pass meanwhile can't send it again.
    final pending = _refreshAttempts[key] = (
      outcome: _GenerateOutcome.pending,
      shortage: null,
    );
    if (picked.isNotEmpty && !_resyncPending && _isSameDay(now(), date)) {
      state = AsyncData(picked);
    }
    final inputsEpoch = _inputsEpoch;
    void record(_GenerateOutcome? outcome, DailyOutfitShortage? shortage) {
      // Only its own entry: a revalidation or retry may have replaced it.
      if (!_isCurrent(generation) ||
          inputsEpoch != _inputsEpoch ||
          !identical(_refreshAttempts[key], pending)) {
        return;
      }
      if (outcome == null) {
        _refreshAttempts.remove(key);
      } else {
        _refreshAttempts[key] = (outcome: outcome, shortage: shortage);
      }
    }

    try {
      final fresh = await _generate(service, date, generation);
      record(_GenerateOutcome.succeeded, null);
      return fresh.isEmpty ? picked : fresh;
    } on AuthExpiredException {
      rethrow;
    } catch (e) {
      debugLog('DailyOutfitNotifier: refresh generate failed: $e');
      final outcome = _outcomeOf(e);
      final shortage = outcome == _GenerateOutcome.rejected
          ? DailyOutfitShortage.fromParams((e as ApiException).params)
          : null;
      record(outcome, shortage);
      return picked.isEmpty ? picked.withShortage(shortage) : picked;
    }
  }

  /// Generates over [current], keeping it when that fails (the backend
  /// keeps the stored plan on a refusal) or finds nothing.
  Future<DailyOutfitPlan> _repick(
    DailyOutfitService service,
    DateTime date,
    int generation,
    DailyOutfitPlan current,
  ) async {
    try {
      final fresh = await _generate(service, date, generation);
      return fresh.isEmpty ? current : fresh;
    } on AuthExpiredException {
      rethrow;
    } catch (e) {
      debugLog('DailyOutfitNotifier: re-pick failed, keeping the plan: $e');
      return current;
    }
  }

  /// Short of the options asked for, or one of them only near the day: a
  /// changed wardrobe may give a better plan. Three comfortable options (or
  /// options of unknown fit, when the day's temperature is unknown) stay.
  static bool _isImprovable(DailyOutfitPlan plan) =>
      plan.length < 1 + alternativesPerDay ||
      plan.any((o) => o.temperatureFit == TemperatureFit.near);

  /// Whether an outfit matching [test] can change today's plan: one in the
  /// plan, or — with no options yet, or an improvable plan — any candidate.
  /// Unknown outfits count as affected.
  bool _affectsPlan(bool Function(Outfit) test) {
    final plan = state.value;
    if (plan != null && plan.isNotEmpty) {
      if (plan.any(test)) return true;
      if (!_isImprovable(plan)) return false;
    }
    final groups = ref.read(outfitsProvider).value;
    return groups == null || outfitGroupCovers(groups).any(test);
  }

  /// Re-reads today's plan after something it was judged by changed, lets a
  /// refused day generate once more, and an improvable plan re-pick once.
  void _revalidate(int generation) {
    if (!_isCurrent(generation)) return;
    _inputsEpoch++;
    _refused = null;
    _refreshAttempts.clear();
    _repickPending = true;
    _requestSync(generation);
  }

  static Map<int, String?>? _candidatesOf(List<OutfitGroup>? groups) =>
      groups == null
      ? null
      : {
          for (final o in outfitGroupCovers(groups))
            if (o.status == 'completed') o.id: o.resultImageCacheKey,
        };

  /// What a candidates change means for today's plan: a mutation when it
  /// can change the plan — any change with no options, an option of it gone,
  /// or a new outfit for an improvable plan. A re-rendered option only needs
  /// re-reading. Neither a new outfit beside three comfortable options nor a
  /// deleted outfit outside the plan disturbs it.
  _CandidatesChange _candidatesChange(
    Map<int, String?> before,
    Map<int, String?> after,
  ) {
    if (_sameCandidates(before, after)) return _CandidatesChange.none;
    final plan = state.value;
    if (plan == null || plan.isEmpty) return _CandidatesChange.mutation;
    final optionGone = plan.any(
      (o) => before.containsKey(o.id) && !after.containsKey(o.id),
    );
    final added = after.keys.any((id) => !before.containsKey(id));
    if (optionGone || (added && _isImprovable(plan))) {
      return _CandidatesChange.mutation;
    }
    final optionRerendered = plan.any(
      (o) => before.containsKey(o.id) && after[o.id] != before[o.id],
    );
    return optionRerendered ? _CandidatesChange.reread : _CandidatesChange.none;
  }

  static bool _sameCandidates(Map<int, String?> a, Map<int, String?> b) =>
      a.length == b.length &&
      a.entries.every((e) => b.containsKey(e.key) && b[e.key] == e.value);

  static bool _isInsufficientOutfitData(Object e) =>
      e is ApiException && e.errorCode == 'INSUFFICIENT_OUTFIT_DATA';

  /// Queues a pass of the read loop (see [build] for what triggers one): it
  /// starts one, or — while one is running — has it run one more pass,
  /// shared by every request meanwhile. Completes when the loop ends. Reads
  /// in place: only [refresh] shows loading (it would swap Home's carousel
  /// for its fallback).
  Future<void> _requestSync(int generation) {
    if (!_isCurrent(generation)) return Future.value();
    _resyncPending = true;
    final running = _loopDone;
    if (_loopFor == generation && running != null) return running.future;
    _loopFor = generation;
    final done = _loopDone = Completer<void>();
    _drain(generation, done);
    return done.future;
  }

  /// Runs passes while one is pending. A pass's answer is written only if
  /// nothing was queued during it: a queued pass follows and is newer.
  Future<void> _drain(int generation, Completer<void> done) async {
    try {
      while (_resyncPending && _isCurrent(generation)) {
        _resyncPending = false;
        final next = await AsyncValue.guard(() => _fetch(generation));
        if (!_isCurrent(generation)) return;
        if (!_resyncPending) state = next;
      }
    } finally {
      if (_loopFor == generation) {
        _loopFor = null;
        _loopDone = null;
      }
      done.complete();
    }
  }

  bool get _isStale =>
      (state.value?.isNotEmpty ?? false) &&
      anySignedUrlExpired(state.value!.map((o) => o.imageUrl));

  /// Re-fetches only if the plan is empty or its image URLs have expired.
  Future<void> refreshIfNeeded() async {
    if (state.isLoading) return;
    if (!state.hasValue || state.value!.isEmpty || _isStale) {
      await refresh();
    }
  }

  /// Shows loading, then re-reads through the same loop as events (joining
  /// it if one is running). Completes when that loop ends, so with any
  /// change notified before then already applied.
  ///
  /// [userInitiated] is the user's own pull to refresh, never an automatic
  /// read (resume, timers, a new day, [refreshIfNeeded]): it re-reads in
  /// place, keeping today's options on screen, and lets a generate that
  /// failed transiently (no reply, timeout, 5xx) run again. A refusal, a
  /// re-pick that succeeded and fitting options stay as they are; the
  /// backend's `refresh_required` and the empty-plan path decide whether
  /// to generate.
  Future<void> refresh({bool userInitiated = false}) {
    if (userInitiated) {
      _retryTransientPending = true;
    } else {
      state = const AsyncLoading();
    }
    return _requestSync(_generation);
  }

  /// Replaces the option with [outfit]'s id; its fit to the day and its
  /// pin stay (copies from other endpoints carry neither).
  void updateOutfit(Outfit outfit) {
    final current = state.value;
    if (current == null || !current.any((o) => o.id == outfit.id)) return;
    state = AsyncData(
      current.withOutfits([
        for (final o in current)
          o.id == outfit.id
              ? outfit.copyWith(
                  temperatureFit: o.temperatureFit,
                  temperatureHint: o.temperatureHint,
                  isPinned: o.isPinned,
                )
              : o,
      ]),
    );
  }

  /// Optimistic favorite toggle shared by Home and Today's Outfit. Rolls
  /// back and rethrows on failure; the caller owns the error UI.
  Future<void> toggleOutfitFavorite(Outfit target) async {
    if (!_favoriteInFlight.add(target.id)) return;
    final generation = _generation;
    final next = target.copyWith(isFavorite: !target.isFavorite);
    final outfits = ref.read(outfitsProvider.notifier);
    updateOutfit(next);
    try {
      await OutfitService().updateOutfit(
        target.groupId,
        target.id,
        isFavorite: next.isFavorite,
      );
      outfits.updateOutfitFavorite(target.id, isFavorite: next.isFavorite);
    } catch (_) {
      if (_isCurrent(generation)) updateOutfit(target);
      rethrow;
    } finally {
      _favoriteInFlight.remove(target.id);
    }
  }

  /// Optimistic tag update for Today's Outfit's tag sheet; syncs
  /// [outfitsProvider] once saved. A null [temperature] leaves it as is.
  /// Rolls back and rethrows on failure.
  Future<void> updateOutfitTags(
    Outfit target, {
    required List<String> style,
    OutfitTemperatureEdit? temperature,
  }) async {
    final generation = _generation;
    final updated = target.copyWith(
      style: style,
      suitableTemperature: optimisticOutfitTemperature(target, temperature),
    );
    final outfits = ref.read(outfitsProvider.notifier);
    updateOutfit(updated);
    try {
      final saved = await OutfitService().updateOutfit(
        target.groupId,
        target.id,
        style: style,
        suitableTemperature: temperature,
      );
      // Going back to automatic is only known from the reply.
      final settled = updated.copyWith(
        suitableTemperature: saved.suitableTemperature,
        temperatureBands: saved.temperatureBands,
      );
      if (_isCurrent(generation)) updateOutfit(settled);
      outfits.updateOutfitTags(
        target.id,
        style: style,
        suitableTemperature: settled.suitableTemperature,
        temperatureBands: settled.temperatureBands,
      );
    } catch (_) {
      if (_isCurrent(generation)) updateOutfit(target);
      rethrow;
    }
  }
}

enum _CandidatesChange { none, reread, mutation }

/// How a daily generate ended, for the guards that keep it from repeating.
enum _GenerateOutcome {
  /// Sent; no answer yet.
  pending,
  succeeded,

  /// 422 `INSUFFICIENT_OUTFIT_DATA`: the same inputs are refused again.
  rejected,

  /// No reply, a timeout or a 5xx: the user's pull to refresh may retry.
  transient,

  /// Any other failure (a 4xx, a malformed reply): only a change to what it
  /// judged retries it.
  terminal,
}

typedef _Attempt = ({_GenerateOutcome outcome, DailyOutfitShortage? shortage});
