import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../data/outfit_temperature_band.dart';
import '../../data/style_type.dart';
import '../../data/temperature_fit.dart';
import '../config/app_config.dart';
import '../utils/analytics.dart';
import '../utils/debug_log.dart';
import '../utils/try_on_request.dart' show mayStillBeRunning;
import 'api_exception.dart';
import 'base_service.dart';
import 'points_service.dart';

/// The garments AI Styling picked, and how they fit the requested
/// temperature (null fit when none was sent, or on an older backend).
typedef OutfitAdvice = ({
  List<int> garmentIds,
  TemperatureFit? temperatureFit,
  TemperatureHint? temperatureHint,
});

/// AI Styling's request got no reply, or was still running when waiting
/// ended: it may yet finish — and be charged, or refunded if it fails. Not a
/// failure. Retrying the same operation must reuse its Idempotency-Key.
class OutfitAdviceOutcomeUnknown implements Exception {
  /// The user stopped waiting, rather than the reply being lost.
  final bool stopped;

  const OutfitAdviceOutcomeUnknown({this.stopped = false});
}

/// Add Outfit's "Complete with AI": the backend fills in the rest of an
/// outfit around the picked garments. Text-only — no try-on image, no
/// OutfitGroup created. Locked garments go as `garment_ids`, which the
/// backend always keeps in the result.
class GarmentRecommendationService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/outfit/advice';

  /// How long an operation keeps resending, from its first request and
  /// counting the requests' own time: past the backend's ~3 minute lease,
  /// after which it has finished or answers 504 `OUTFIT_ADVICE_EXPIRED`.
  @visibleForTesting
  static Duration waitBudget = const Duration(seconds: 200);

  /// Pauses before the 1st, 2nd, ... resend; the last one repeats. About 23
  /// requests at most within [waitBudget].
  static const _resendDelays = [
    Duration(seconds: 2),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 6),
    Duration(seconds: 8),
    Duration(seconds: 10),
  ];

  /// Up to this much longer, at random, so many clients don't resend in
  /// step.
  static const _maxJitter = 0.2;

  @visibleForTesting
  static DateTime Function() now = DateTime.now;
  @visibleForTesting
  static Future<void> Function(Duration) sleep = Future<void>.delayed;
  @visibleForTesting
  static Random random = Random();

  /// The pause before resend number [resend] (0-based), jitter included.
  @visibleForTesting
  static Duration resendDelay(int resend, Random random) {
    final base = _resendDelays[min(resend, _resendDelays.length - 1)];
    return base * (1 + random.nextDouble() * _maxJitter);
  }

  static const _requestTimeout = Duration(seconds: 45);

  /// One paid operation, identified by [idempotencyKey]: the backend runs
  /// (and charges) a key once and replays its result. Accumulate
  /// [excludeGarmentIds] across re-runs so a rejected suggestion doesn't
  /// resurface. [garmentIds] wins over the exclude list.
  ///
  /// While the backend says the key is still running (409
  /// `OUTFIT_ADVICE_IN_PROGRESS`) it resends the same body under the same
  /// key after a growing pause ([resendDelay]), until [waitBudget] has
  /// passed or [isStopped] — nothing is sent once either holds. A lost reply is resent
  /// only once that 409 has shown the backend honours the key — an older
  /// backend ignores it and would charge again — otherwise it throws
  /// [OutfitAdviceOutcomeUnknown], as it does when time or waiting runs
  /// out. The balance is re-read once the operation ends, whatever the
  /// outcome.
  ///
  /// The backend ignores `style` for now and always infers it from the
  /// user's Style Taste analysis.
  Future<OutfitAdvice> completeOutfit({
    required String idempotencyKey,
    required List<int> garmentIds,
    StyleType? style,
    OutfitTemperatureBand? temperatureBand,
    double? temperatureC,
    List<int> excludeGarmentIds = const [],
    bool Function()? isStopped,
  }) async {
    debugLog(
      '--- completeOutfit: garmentIds=$garmentIds '
      'excludeGarmentIds=$excludeGarmentIds '
      'style=${style?.apiValue} '
      'temperatureBand=${temperatureBand?.apiValue} ---',
    );
    final ensureSession = sessionGuard();
    final uri = Uri.parse(_baseUrl);
    final body = jsonEncode({
      'style': ?style?.apiValue,
      // The backend reads temperature_band first; temperature_c is for
      // backends that predate it.
      'temperature_band': ?temperatureBand?.apiValue,
      'temperature_c': temperatureC,
      'garment_ids': garmentIds,
      'exclude_garment_ids': excludeGarmentIds,
    });
    return PointsService.charged(
      feature: ChargedFeature.completeOutfit,
      () async {
        final deadline = now().add(waitBudget);
        var resends = 0;
        var keyHonoured = false;
        while (true) {
          ensureSession();
          // A resend never outlives the budget it was sent within.
          final left = deadline.difference(now());
          final timeout = resends == 0 || left > _requestTimeout
              ? _requestTimeout
              : (left < const Duration(seconds: 1)
                    ? const Duration(seconds: 1)
                    : left);
          try {
            final res = await withAuth(
              (token) => http
                  .post(
                    uri,
                    headers: {
                      ...authHeaders(token),
                      'Idempotency-Key': idempotencyKey,
                    },
                    body: body,
                  )
                  .timeout(timeout),
            );
            if (res.statusCode == 402) {
              Analytics.pointsInsufficient(ChargedFeature.completeOutfit);
            }
            return _parse(decodeMap(res, op: 'completeOutfit'));
          } catch (e) {
            final running =
                e is ApiException && e.errorCode == 'OUTFIT_ADVICE_IN_PROGRESS';
            if (running) keyHonoured = true;
            final lost = !running && mayStillBeRunning(e);
            if (!running && !lost) rethrow;
            if (lost && !keyHonoured) throw const OutfitAdviceOutcomeUnknown();
            final remaining = deadline.difference(now());
            if (remaining <= Duration.zero) {
              throw const OutfitAdviceOutcomeUnknown();
            }
            final pause = resendDelay(resends++, random);
            debugLog('completeOutfit: still running, asking again in $pause');
            await sleep(pause < remaining ? pause : remaining);
            if (isStopped?.call() ?? false) {
              throw const OutfitAdviceOutcomeUnknown(stopped: true);
            }
            if (!now().isBefore(deadline)) {
              throw const OutfitAdviceOutcomeUnknown();
            }
          }
        }
      },
    );
  }

  static OutfitAdvice _parse(Map<String, dynamic> envelope) {
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw Exception('completeOutfit: response missing outfit data object');
    }
    final ids = data['selected_garment_ids'];
    if (ids is! List) {
      throw Exception('completeOutfit: response missing selected_garment_ids');
    }
    return (
      garmentIds: ids.map((id) => (id as num).toInt()).toList(),
      temperatureFit: TemperatureFit.fromApiValue(data['temperature_fit']),
      temperatureHint: TemperatureHint.fromApiValue(data['temperature_hint']),
    );
  }
}
