import 'dart:math';

import 'debug_log.dart';

/// Pauses before the 1st, 2nd, ... resend of a keyed paid request the backend
/// says is still running (AI Styling, Closet Match, Match a Look); the last
/// one repeats.
const _resendDelays = [
  Duration(seconds: 2),
  Duration(seconds: 2),
  Duration(seconds: 4),
  Duration(seconds: 6),
  Duration(seconds: 8),
  Duration(seconds: 10),
];

/// Up to this much longer, at random, so many clients don't resend in step.
const _maxJitter = 0.2;

/// The pause before resend number [resend] (0-based), jitter included.
Duration keyedResendDelay(int resend, Random random) {
  final base = _resendDelays[min(resend, _resendDelays.length - 1)];
  return base * (1 + random.nextDouble() * _maxJitter);
}

/// Sends a keyed paid request until the backend answers it. A reply that says
/// the key is still running ([isRunning]) is resent with the same key after
/// [keyedResendDelay], within [waitBudget] from the first send, the requests'
/// own time included. A lost reply ([isLost]) is resent only once a running
/// reply has shown the backend honours keys (an older one would charge
/// again). Otherwise, or once the budget is spent, it throws [unknown()]:
/// the outcome is unknown and the caller keeps the key for a retry.
/// [send] gets the timeout its request may take. [honoursKey] narrows which
/// running replies prove that (default: all of them).
Future<T> sendKeyedRequest<T>({
  required Future<T> Function(Duration timeout) send,
  required bool Function(Object error) isRunning,
  required bool Function(Object error) isLost,
  required Exception Function() unknown,
  required void Function() ensureSession,
  required Duration waitBudget,
  required Duration requestTimeout,
  required DateTime Function() now,
  required Future<void> Function(Duration) sleep,
  required Random random,
  bool Function(Object error)? honoursKey,
  String op = 'keyed request',
}) async {
  final deadline = now().add(waitBudget);
  var resends = 0;
  var keyHonoured = false;
  while (true) {
    ensureSession();
    // A resend never outlives the budget it was sent within.
    final left = deadline.difference(now());
    final timeout = resends == 0 || left > requestTimeout
        ? requestTimeout
        : (left < const Duration(seconds: 1)
              ? const Duration(seconds: 1)
              : left);
    try {
      return await send(timeout);
    } catch (e) {
      final running = isRunning(e);
      if (running && (honoursKey?.call(e) ?? true)) keyHonoured = true;
      final lost = !running && isLost(e);
      if (!running && !lost) rethrow;
      if (lost && !keyHonoured) throw unknown();
      final remaining = deadline.difference(now());
      if (remaining <= Duration.zero) throw unknown();
      final pause = keyedResendDelay(resends++, random);
      debugLog('$op: still running, asking again in $pause');
      await sleep(pause < remaining ? pause : remaining);
      if (!now().isBefore(deadline)) throw unknown();
    }
  }
}
