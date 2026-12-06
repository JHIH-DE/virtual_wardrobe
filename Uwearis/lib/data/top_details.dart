import 'api_enum.dart';

/// Backend `top_details.neckline`.
enum TopNeckline {
  crew,
  vNeck,
  scoop,
  boat,
  square,
  henley,
  polo,
  shirtCollar,
  mockNeck,
  turtleneck,
  hooded,
  other,
}

/// How wide the neck opening is.
enum NecklineWidth { narrow, regular, wide }

/// The neckline's rib or binding.
enum NecklineRib { none, thin, regular, thick }

extension TopNecklineX on TopNeckline {
  String get apiValue => snakeApiValue(this);
}

extension NecklineWidthX on NecklineWidth {
  String get apiValue => snakeApiValue(this);
}

extension NecklineRibX on NecklineRib {
  String get apiValue => snakeApiValue(this);
}

/// `Garment.top_details` (category Top only). The AI fills it at upload and
/// the user may correct it; any field may be null (couldn't tell). A value
/// this app doesn't know reads as null and is never sent back, so it isn't
/// overwritten.
class TopDetails {
  final TopNeckline? neckline;
  final NecklineWidth? necklineWidth;
  final NecklineRib? necklineRib;

  const TopDetails({this.neckline, this.necklineWidth, this.necklineRib});

  bool get isEmpty =>
      neckline == null && necklineWidth == null && necklineRib == null;

  TopDetails copyWith({
    TopNeckline? neckline,
    NecklineWidth? necklineWidth,
    NecklineRib? necklineRib,
  }) {
    return TopDetails(
      neckline: neckline ?? this.neckline,
      necklineWidth: necklineWidth ?? this.necklineWidth,
      necklineRib: necklineRib ?? this.necklineRib,
    );
  }

  factory TopDetails.fromJson(Map<String, dynamic> json) => TopDetails(
    neckline: enumFromSnakeApiValue(json['neckline'], TopNeckline.values),
    necklineWidth: enumFromSnakeApiValue(
      json['neckline_width'],
      NecklineWidth.values,
    ),
    necklineRib: enumFromSnakeApiValue(
      json['neckline_rib'],
      NecklineRib.values,
    ),
  );

  /// Only the set fields: PATCH merges field by field, so a field left out
  /// keeps whatever the backend has (including a value this app can't read).
  Map<String, dynamic> toJson() => {
    'neckline': ?neckline?.apiValue,
    'neckline_width': ?necklineWidth?.apiValue,
    'neckline_rib': ?necklineRib?.apiValue,
  };

  @override
  bool operator ==(Object other) =>
      other is TopDetails &&
      other.neckline == neckline &&
      other.necklineWidth == necklineWidth &&
      other.necklineRib == necklineRib;

  @override
  int get hashCode => Object.hash(neckline, necklineWidth, necklineRib);
}

/// A `top_details` value from the API; null when absent or nothing in it is
/// readable.
TopDetails? parseTopDetails(Object? json) {
  if (json is! Map<String, dynamic>) return null;
  final details = TopDetails.fromJson(json);
  return details.isEmpty ? null : details;
}
