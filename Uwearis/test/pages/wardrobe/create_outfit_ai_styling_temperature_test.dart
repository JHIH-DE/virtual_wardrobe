import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/adjustment_options_provider.dart';
import 'package:uwearis/core/providers/backgrounds_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/core/providers/sub_category_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/garment_sub_category.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/widgets/common/cards/swipe_action_card.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';

import '../../helpers/ai_styling.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/widget_harness.dart';

// AI Styling (POST /outfit/advice) under Outfit Temperature v2: a pick that
// is only near the requested temperature says so briefly; one outside it is
// a warning, never shown as an ordinary suggestion.

Garment _garment(int id, GarmentCategory category) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
);

final _closet = [
  _garment(1, GarmentCategory.top),
  _garment(2, GarmentCategory.bottom),
  _garment(3, GarmentCategory.shoes),
];

Future<void> _runAdvice(
  WidgetTester tester,
  Map<String, dynamic> temperatureFields,
) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final client = MockClient(
    (request) async => jsonResponse(
      envelope({
        'selected_garment_ids': [1, 2, 3],
        'items': <dynamic>[],
        ...temperatureFields,
      }),
    ),
  );
  await http.runWithClient(() async {
    await pumpApp(
      tester,
      const CreateOutfitPage(),
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier(_closet, refreshReseeds: true),
        ),
        adjustmentOptionsProvider.overrideWith((ref, _) async => const {}),
        subCategoryCatalogProvider.overrideWith(
          (ref, _) async => SubCategoryCatalog(const {}),
        ),
        backgroundsProvider.overrideWith((ref, _) async => const []),
        profileProvider.overrideWith(SeededProfileNotifier.new),
      ],
    );
    await tester.pump();
    await runAiStyling(tester);
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
  }, () => client);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    setUpFakeAuth();
  });

  testWidgets('comfortable: the picks, nothing else', (tester) async {
    await _runAdvice(tester, {'temperature_fit': 'comfortable'});
    expect(find.byType(SwipeActionCard), findsNWidgets(3));
    expect(find.byType(AppDialog), findsNothing);
    expect(find.textContaining('may feel'), findsNothing);
  });

  testWidgets('an older backend (no fit): the picks, nothing else', (
    tester,
  ) async {
    await _runAdvice(tester, const {});
    expect(find.byType(SwipeActionCard), findsNWidgets(3));
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('near: a short note of which way it misses', (tester) async {
    await _runAdvice(tester, {
      'temperature_fit': 'near',
      'temperature_hint': 'may_feel_warm',
    });
    expect(find.byType(SwipeActionCard), findsNWidgets(3));
    expect(
      find.text(
        'This outfit may feel a little warm at the temperature you picked.',
      ),
      findsOneWidget,
    );
    expect(find.byType(AppDialog), findsNothing);
  });

  testWidgets('outside: a warning that names the direction', (tester) async {
    await _runAdvice(tester, {
      'temperature_fit': 'outside',
      'temperature_hint': 'may_feel_cold',
    });
    expect(find.byType(SwipeActionCard), findsNWidgets(3));
    expect(
      find.descendant(
        of: find.byType(AppDialog),
        matching: find.text('Not suited to this temperature'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('likely to feel too cold'), findsOneWidget);
    // No "closest outfit" claim: the backend doesn't promise one.
    expect(find.textContaining('closest'), findsNothing);
  });

  testWidgets('outside without a direction still warns', (tester) async {
    await _runAdvice(tester, {'temperature_fit': 'outside'});
    expect(find.textContaining('may not be comfortable'), findsOneWidget);
  });
}
