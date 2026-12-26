import 'dart:math';

final _random = Random.secure();

/// A random UUID v4 for the `Idempotency-Key` header: one per user action,
/// reused by that action's retries so the backend can drop duplicates.
String newIdempotencyKey() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// How long a key kept after an unknown outcome still stands for its
/// attempt, from when it was made. Every keyed wait budget ends well within
/// it, so past it that attempt has finished either way, and a new tap is a
/// new request rather than a replay of an old result.
const keptKeyMaxAge = Duration(minutes: 30);

/// Whether a key made at [madeAtMs] (milliseconds since epoch; anything
/// else, as in a record kept before this limit, counts as expired) is past
/// [keptKeyMaxAge] at [now].
bool isKeptKeyExpired(Object? madeAtMs, DateTime now) =>
    madeAtMs is! int ||
    now.difference(DateTime.fromMillisecondsSinceEpoch(madeAtMs)) >=
        keptKeyMaxAge;

/// Whether a keyed charged request's error is the backend's own answer for
/// that key (so the key ends): an `error_code` or a 4xx. Not a bare 5xx, and
/// not the catch-all `INTERNAL_SERVER_ERROR`, which can follow the charge
/// and the work: both are unknown outcomes and keep the key.
bool isKeyedAnswer({required int? statusCode, required String? errorCode}) =>
    (errorCode != null && errorCode != 'INTERNAL_SERVER_ERROR') ||
    (statusCode != null && statusCode >= 400 && statusCode < 500);
