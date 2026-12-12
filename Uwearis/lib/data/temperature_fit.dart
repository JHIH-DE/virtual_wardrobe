import 'api_enum.dart';

/// Backend `TemperatureFit`: how an outfit's suitable range sits against a
/// day's felt temperature (Daily) or the requested one (Outfit Advice).
/// An unknown value parses as null, like a missing one.
enum TemperatureFit {
  /// Inside the range.
  comfortable,

  /// Just outside it; picked only when nothing is [comfortable].
  near,

  /// Further out: never a recommendation.
  outside;

  static TemperatureFit? fromApiValue(Object? value) =>
      enumFromSnakeApiValue(value, values);
}

/// Backend `TemperatureHint`: which way an outfit that isn't comfortable
/// misses. Unknown parses as null.
enum TemperatureHint {
  mayFeelCold,
  mayFeelWarm;

  static TemperatureHint? fromApiValue(Object? value) =>
      enumFromSnakeApiValue(value, values);
}
