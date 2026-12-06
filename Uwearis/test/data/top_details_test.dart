import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/top_details.dart';

void main() {
  group('TopDetails', () {
    test('parses every field', () {
      final d = TopDetails.fromJson({
        'neckline': 'v_neck',
        'neckline_width': 'wide',
        'neckline_rib': 'thick',
      });
      expect(d.neckline, TopNeckline.vNeck);
      expect(d.necklineWidth, NecklineWidth.wide);
      expect(d.necklineRib, NecklineRib.thick);
    });

    test('an unknown or null value reads as null and is never sent', () {
      final d = TopDetails.fromJson({
        'neckline': 'cowl',
        'neckline_width': null,
        'neckline_rib': 'thin',
        'pocket': 'chest',
      });
      expect(d.neckline, isNull);
      expect(d.toJson(), {'neckline_rib': 'thin'});
    });

    test('every value round-trips', () {
      for (final n in TopNeckline.values) {
        expect(TopDetails.fromJson({'neckline': n.apiValue}).neckline, n);
      }
      expect(TopNeckline.shirtCollar.apiValue, 'shirt_collar');
      expect(TopNeckline.mockNeck.apiValue, 'mock_neck');
    });

    test('parseTopDetails: absent or unreadable is null', () {
      expect(parseTopDetails(null), isNull);
      expect(parseTopDetails({'neckline': null}), isNull);
      expect(parseTopDetails({'neckline': 'crew'})?.neckline, TopNeckline.crew);
    });
  });

  group('Garment.topDetails', () {
    test('parses top_details and survives toJson / copyWith', () {
      final g = Garment.fromJson({
        'id': 1,
        'name': 'Tee',
        'category': 'Top',
        'top_details': {'neckline': 'crew', 'neckline_rib': 'thick'},
      });
      expect(
        g.topDetails,
        const TopDetails(
          neckline: TopNeckline.crew,
          necklineRib: NecklineRib.thick,
        ),
      );
      expect(Garment.fromJson(g.toJson()).topDetails, g.topDetails);
      expect(g.copyWith(name: 'x').topDetails, g.topDetails);
      expect(g.copyWith(clearTopDetails: true).topDetails, isNull);
    });

    test('a garment without it has none', () {
      expect(
        Garment.fromJson({
          'id': 1,
          'name': 'Tee',
          'category': 'Top',
        }).topDetails,
        isNull,
      );
    });
  });
}
