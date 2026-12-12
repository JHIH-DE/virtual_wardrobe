import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/data/garment.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

// Editing a garment makes the backend recalculate the suitable temperature
// of every outfit wearing it, so My Outfits re-reads — only then.

void main() {
  setUp(setUpFakeAuth);

  test('a garment some outfit wears re-reads the list; any other '
      "doesn't", () async {
    var listReads = 0;
    final client = MockClient((request) async {
      if (request.url.path.contains('/garments/')) {
        return jsonResponse(
          envelope({
            'id': int.parse(request.url.pathSegments.last),
            'name': 'Coat',
            'category': 'outer',
            'sub_category': 'coat',
            'upload_url': '',
            'object_name': '',
          }),
        );
      }
      listReads++;
      return jsonResponse(
        envelope({
          'total': 1,
          'items': [
            {
              'group_id': 1,
              'outfits': [
                {
                  'outfit_id': 1,
                  'group_id': 1,
                  'garment_ids': [10, 11],
                  'suitable_temp_min_c': 10 + listReads,
                  'suitable_temp_max_c': 18,
                },
              ],
            },
          ],
        }),
      );
    });
    await http.runWithClient(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.listen(outfitsProvider, (_, _) {});
      await container.read(outfitsProvider.future);
      expect(listReads, 1);

      Garment garment(int id) => Garment(
        id: id,
        name: 'Coat',
        category: GarmentCategory.outer,
        subCategory: 'coat',
        uploadUrl: '',
        objectName: '',
      );

      await GarmentService().updateGarment(garment(99));
      await pumpEventQueue();
      expect(listReads, 1);

      await GarmentService().updateGarment(garment(11));
      await pumpEventQueue();
      expect(listReads, 2);
      final outfit = container.read(outfitsProvider).value!.single.cover!;
      expect(outfit.suitableTempMinC, 12);
    }, () => client);
  });
}
