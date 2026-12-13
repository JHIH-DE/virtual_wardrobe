import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/points_fixture.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/widget_harness.dart';

const _backgrounds = [
  {'id': 0, 'name': 'default_fitting_room', 'label': 'Fitting Room'},
  {'id': 7, 'name': 'tokyo_street', 'label': 'Tokyo Street'},
  {'id': 9, 'name': 'beach', 'label': 'Beach', 'category': 'nature'},
];

Outfit _outfit({String imageUrl = 'https://img.example/1.png', int? bg}) =>
    Outfit(id: 1, groupId: 3, imageUrl: imageUrl, backgroundId: bg);

void main() {
  setUp(setUpFakeAuth);

  void useTallSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1000, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// Every regenerate's JSON body; [onRegenerate] answers it.
  MockClient client(
    List<Map<String, dynamic>> bodies, {
    Future<http.Response> Function()? onRegenerate,
    Future<http.Response> Function()? onStatus,
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/regenerate')) {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return onRegenerate != null
            ? onRegenerate()
            : jsonResponse(
                envelope({
                  'outfit_id': 1,
                  'group_id': 3,
                  'result_image_url': 'https://img.example/1b.png',
                }),
              );
      }
      if (path.endsWith('/backgrounds')) {
        return jsonResponse(envelope(_backgrounds));
      }
      if (path.contains('/outfit/generations/') && onStatus != null) {
        return onStatus();
      }
      if (isPointsSummaryPath(path)) {
        return jsonResponse(envelope(pointsSummaryJson(balance: 100)));
      }
      return jsonResponse(envelope({'items': []}));
    });
  }

  Future<void> pumpPage(WidgetTester tester, Outfit outfit) async {
    useTallSurface(tester);
    await pumpApp(
      tester,
      OutfitDetailsPage(outfit: outfit),
      overrides: [profileProvider.overrideWith(SeededProfileNotifier.new)],
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> openTryOn(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_horiz).first);
    await tester.pump(const Duration(milliseconds: 500));
    final item = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data == 'Regenerate Try-On' || w.data == 'Generate Try-On'),
    );
    await tester.tap(item.last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> pumpFor(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  }

  testWidgets('Regenerate Try-On starts on the outfit\'s background and '
      'sends the one picked', (tester) async {
    final bodies = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit(bg: 7));
      await openTryOn(tester);

      final dialog = find.byType(AppDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Tokyo Street')),
        findsOneWidget,
      );

      await tester.tap(find.text('Tokyo Street'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Beach'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.descendant(of: dialog, matching: find.text('Beach')),
        findsOneWidget,
      );

      await tester.tap(find.text('Regenerate Try-On').last);
      await pumpFor(tester, 1);
    }, () => client(bodies));

    expect(bodies, [
      {'background_id': 9},
    ]);
  });

  testWidgets('Generate Try-On on the board starts on the Fitting Room and '
      'sends it', (tester) async {
    final bodies = <Map<String, dynamic>>[];
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit(imageUrl: ''));
      await openTryOn(tester);

      expect(find.text('Generate a try-on photo?'), findsOneWidget);
      expect(find.text('Fitting Room'), findsOneWidget);
      await tester.tap(find.text('Generate Try-On').last);
      await pumpFor(tester, 1);
    }, () => client(bodies));

    expect(bodies, [
      {'background_id': 0},
    ]);
  });

  testWidgets('a retry after an unknown outcome offers no picker and resends '
      'the background it was sent with', (tester) async {
    final bodies = <Map<String, dynamic>>[];
    var timeOut = true;
    await http.runWithClient(
      () async {
        await pumpPage(tester, _outfit(bg: 7));
        await openTryOn(tester);
        await tester.tap(find.text('Tokyo Street'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Beach'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Regenerate Try-On').last);
        await pumpFor(tester, 2);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump(const Duration(milliseconds: 300));

        timeOut = false;
        await openTryOn(tester);
        expect(find.text('Try Again?'), findsOneWidget);
        expect(find.text('Beach'), findsNothing);
        await tester.tap(find.text('Retry'));
        await pumpFor(tester, 2);
      },
      () => client(
        bodies,
        onRegenerate: () async => timeOut
            ? throw TimeoutException('slow')
            : jsonResponse(
                envelope({
                  'outfit_id': 1,
                  'group_id': 3,
                  'result_image_url': 'https://img.example/1b.png',
                }),
              ),
        onStatus: () async =>
            jsonResponse({'success': false, 'message': 'x'}, status: 422),
      ),
    );

    expect(bodies, [
      {'background_id': 9},
      {'background_id': 9},
    ]);
  });
}
