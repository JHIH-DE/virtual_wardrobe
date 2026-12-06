/// For enums whose API value is their name in snake_case (`shoulderBag` ↔
/// `shoulder_bag`).
String snakeApiValue(Enum value) => value.name.replaceAllMapped(
  RegExp('[A-Z]'),
  (m) => '_${m[0]!.toLowerCase()}',
);

/// The value whose [snakeApiValue] is [value]; null for anything else.
T? enumFromSnakeApiValue<T extends Enum>(Object? value, List<T> values) {
  if (value is! String) return null;
  for (final v in values) {
    if (snakeApiValue(v) == value) return v;
  }
  return null;
}
