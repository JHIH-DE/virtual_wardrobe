import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/widgets/common/buttons/filter_button.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/widget_harness.dart';

const _shirt = Garment(
  id: 77,
  name: 'Shirt',
  category: GarmentCategory.top,
  subCategory: 'Shirts',
  uploadUrl: '',
  objectName: '',
  imageUrl: '',
  color: 'Black',
);

/// Echoes each PATCH back as the saved garment, with the colour it was
/// sent.
MockClient _backend(List<Map<String, dynamic>> patches) {
  return MockClient((request) async {
    if (request.method == 'PATCH') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      patches.add(body);
      return jsonResponse(
        envelope({
          'id': _shirt.id,
          'name': _shirt.name,
          'category': 'Top',
          'sub_category': 'Shirts',
          'color': body['color'],
          'color_key': body['color'] == 'Multicolor' ? 'multicolor' : null,
          'upload_url': '',
          'object_name': '',
          'image_url': '',
        }),
      );
    }
    return jsonResponse(envelope({'items': <Object>[]}));
  });
}

/// The picker's 44px colour swatches.
Finder _swatches() => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.constraints == const BoxConstraints.tightFor(width: 44, height: 44) &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).shape == BoxShape.circle,
);

Finder _gradientSwatch() => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.constraints == const BoxConstraints.tightFor(width: 44, height: 44) &&
      (w.decoration as BoxDecoration?)?.gradient != null,
);

void main() {
  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openPage(WidgetTester tester, Garment garment) async {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(tester, GarmentDetailsPage(initialGarment: garment));
    await tester.pump();
    await tester.pump();
  }

  Future<void> openColorPicker(WidgetTester tester, String current) async {
    await tester.tap(find.text(current));
    await tester.pumpAndSettle();
  }

  testWidgets('the picker offers the 18 colours plus Multicolor (a '
      'multi-colour swatch) and no Unknown', (tester) async {
    await http.runWithClient(() async {
      await openPage(tester, _shirt);
      await openColorPicker(tester, 'Black');
      expect(_swatches(), findsNWidgets(19));
      expect(_gradientSwatch(), findsOneWidget);
    }, () => _backend([]));
  });

  testWidgets('picking Multicolor saves "Multicolor" and the field shows '
      'it; Clear still empties the colour', (tester) async {
    final patches = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await openPage(tester, _shirt);
      await openColorPicker(tester, 'Black');
      await tester.tap(_gradientSwatch());
      await tester.pumpAndSettle();
      expect(find.text('Multicolor'), findsOneWidget);
      expect(patches.last['color'], 'Multicolor');

      await openColorPicker(tester, 'Multicolor');
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('Select Color'), findsOneWidget);
      expect(patches.last['color'], isNull);
    }, () => _backend(patches));
  });

  testWidgets('a garment saved as Multicolor reads back as Multicolor', (
    tester,
  ) async {
    await http.runWithClient(() async {
      await openPage(
        tester,
        Garment.fromJson({
          'id': 77,
          'name': 'Scarf',
          'category': 'Accessory',
          'color': 'Multicolor',
          'color_key': 'multicolor',
          'color_family': 'multicolor',
        }),
      );
      expect(find.text('Multicolor'), findsOneWidget);
    }, () => _backend([]));
  });

  testWidgets('Traditional Chinese names it 多色', (tester) async {
    tester.platformDispatcher.localesTestValue = [const Locale('zh', 'TW')];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await http.runWithClient(() async {
      await openPage(tester, _shirt.copyWith(color: 'Multicolor'));
      expect(find.text('多色'), findsOneWidget);
    }, () => _backend([]));
  });

  testWidgets('a closet filter chip for Multicolor gets the multi-colour '
      'dot; the others keep their solid one', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: FilterButton(
          isFiltered: false,
          groups: [
            FilterGroup.toggleAll(
              label: 'Color',
              options: const ['All', 'Black', 'Multicolor'],
              selected: () => {'All'},
              onChanged: (_) {},
              swatchOf: (c) => GarmentColorX.tryParse(c)?.color,
              swatchGradientOf: (c) => GarmentColorX.tryParse(c)?.gradient,
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(FilterButton));
    await tester.pumpAndSettle();
    final multi = tester.widget<SelectableChip>(
      find.widgetWithText(SelectableChip, 'Multicolor'),
    );
    expect(multi.swatchGradient, isNotNull);
    final black = tester.widget<SelectableChip>(
      find.widgetWithText(SelectableChip, 'Black'),
    );
    expect(black.swatchGradient, isNull);
    expect(black.swatch, GarmentColor.black.color);
  });
}
