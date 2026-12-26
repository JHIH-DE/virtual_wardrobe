import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/trip_suggestion_provider.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/trip_garment_selection_page.dart';
import 'package:uwearis/features/widgets/common/fields/number_stepper.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/points_fixture.dart';
import '../../helpers/widget_harness.dart';

Garment _garment(int id, GarmentCategory category) => Garment(
  id: id,
  garmentId: id,
  name: 'Item $id',
  category: category,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
);

void main() {
  setUp(setUpFakeAuth);

  http.Client noAdviceClient() =>
      MockClient((request) async => jsonResponse(envelope({}), status: 404));

  testWidgets(
    'a selected Sock renders as a plain GarmentCard — no quantity stepper '
    '(removed feature)',
    (tester) async {
      await http.runWithClient(() async {
        final socks = [_garment(1, GarmentCategory.socks)];
        await pumpApp(
          tester,
          TripGarmentSelectionPage(
            tripId: 7,
            garments: socks,
            initiallySelectedIds: const {1},
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(find.byType(NumberStepper), findsNothing);
        final card = tester.widget<GarmentCard>(find.byType(GarmentCard));
        expect(card.isSelected, isTrue);
      }, noAdviceClient);
    },
  );

  testWidgets(
    'tapping an unselected garment card selects it (still works with the '
    'stepper removed)',
    (tester) async {
      await http.runWithClient(() async {
        final garments = [_garment(1, GarmentCategory.socks)];
        await pumpApp(
          tester,
          TripGarmentSelectionPage(
            tripId: 7,
            garments: garments,
            initiallySelectedIds: const {},
          ),
        );
        await tester.pump();
        await tester.pump();

        var card = tester.widget<GarmentCard>(find.byType(GarmentCard));
        expect(card.isSelected, isFalse);

        await tester.tap(find.byType(GarmentCard));
        await tester.pump();

        card = tester.widget<GarmentCard>(find.byType(GarmentCard));
        expect(card.isSelected, isTrue);
        expect(find.byType(NumberStepper), findsNothing);
      }, noAdviceClient);
    },
  );

  group('paid packing analysis', () {
    const analysisJson = {
      'overall_advice': 'Pack light.',
      'categories': [
        {
          'category': 'Socks',
          'recommended_quantity': 3,
          'already_in_suitcase': 0,
          'suggested_garment_ids': [1],
          'reasoning': 'Three days.',
        },
      ],
    };

    /// No stored analysis; a POST runs one. [balance] is the user's points.
    /// [post] replaces the POST's reply; [storedAfterPost] makes later GETs
    /// find the analysis (it landed even if the reply didn't).
    http.Client client(
      List<String> sent, {
      int balance = 50,
      Future<http.Response> Function()? post,
      bool storedAfterPost = false,
    }) => MockClient((request) async {
      final path = request.url.path;
      if (isPointsSummaryPath(path)) {
        return jsonResponse(
          envelope(
            pointsSummaryJson(
              balance: balance,
              costs: const {'trip_packing': 4},
            ),
          ),
        );
      }
      if (path.endsWith('/packing-analysis')) {
        sent.add(request.method);
        final posted = sent.contains('POST');
        if (request.method == 'GET' && storedAfterPost && posted) {
          return jsonResponse(envelope(analysisJson));
        }
        if (request.method == 'GET') {
          return jsonResponse({
            'success': false,
            'message': 'not found',
            'data': null,
            'error_code': 'PACKING_ANALYSIS_NOT_FOUND',
          }, status: 404);
        }
        if (post != null) return post();
        return jsonResponse(envelope(analysisJson));
      }
      return jsonResponse(envelope({'items': []}));
    });

    Future<void> openPicker(WidgetTester tester) async {
      await pumpApp(
        tester,
        TripGarmentSelectionPage(
          tripId: 7,
          garments: [_garment(1, GarmentCategory.socks)],
          initiallySelectedIds: const {},
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('no stored analysis offers one; it runs only after the '
        'user agrees to the cost', (tester) async {
      final sent = <String>[];
      await http.runWithClient(() async {
        await openPicker(tester);
        expect(find.text('Get AI Suggestions'), findsOneWidget);
        expect(sent, ['GET']);

        await tester.tap(find.text('Get AI Suggestions'));
        await tester.pumpAndSettle();
        expect(find.text('Get Packing Suggestions?'), findsOneWidget);
        expect(find.textContaining('4 points (you have 50)'), findsOneWidget);
        expect(sent, ['GET']);

        await tester.tap(find.text('Analyze for 4 Points'));
        await tester.pumpAndSettle();
        expect(sent, ['GET', 'POST']);
        expect(find.text('Get AI Suggestions'), findsNothing);
        expect(find.text('Recommended 3 · Selected 0'), findsOneWidget);
      }, () => client(sent));
    });

    testWidgets('cancelling sends nothing', (tester) async {
      final sent = <String>[];
      await http.runWithClient(() async {
        await openPicker(tester);
        await tester.tap(find.text('Get AI Suggestions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(sent, ['GET']);
        expect(find.text('Get AI Suggestions'), findsOneWidget);
      }, () => client(sent));
    });

    testWidgets('not enough points says so and sends nothing', (tester) async {
      final sent = <String>[];
      await http.runWithClient(() async {
        await openPicker(tester);
        await tester.tap(find.text('Get AI Suggestions'));
        await tester.pumpAndSettle();
        expect(
          find.text('Packing suggestions need 4 points and you have 3.'),
          findsOneWidget,
        );
        expect(find.text('Analyze for 4 Points'), findsNothing);
        expect(sent, ['GET']);
      }, () => client(sent, balance: 3));
    });

    Future<void> agreeToAnalyze(WidgetTester tester) async {
      await tester.tap(find.text('Get AI Suggestions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analyze for 4 Points'));
      await tester.pumpAndSettle();
    }

    testWidgets('a lost reply whose analysis landed shows it, with no '
        'error', (tester) async {
      final sent = <String>[];
      await http.runWithClient(
        () async {
          await openPicker(tester);
          await agreeToAnalyze(tester);
          expect(sent, ['GET', 'POST', 'GET']);
          expect(find.text('Recommended 3 · Selected 0'), findsOneWidget);
          expect(find.text('Get AI Suggestions'), findsNothing);
          expect(find.textContaining('refunded'), findsNothing);
        },
        () => client(
          sent,
          post: () async => throw http.ClientException('dropped'),
          storedAfterPost: true,
        ),
      );
    });

    testWidgets('a lost reply with nothing stored yet never claims a '
        'refund', (tester) async {
      final sent = <String>[];
      await http.runWithClient(
        () async {
          await openPicker(tester);
          await agreeToAnalyze(tester);
          expect(sent, ['GET', 'POST', 'GET']);
          expect(
            find.textContaining("couldn't confirm whether"),
            findsOneWidget,
          );
          expect(find.textContaining('refunded'), findsNothing);
        },
        () => client(
          sent,
          post: () async => throw http.ClientException('dropped'),
        ),
      );
    });

    testWidgets('a definite failure says the points were refunded', (
      tester,
    ) async {
      final sent = <String>[];
      await http.runWithClient(
        () async {
          await openPicker(tester);
          await agreeToAnalyze(tester);
          expect(sent, ['GET', 'POST']);
          expect(find.textContaining('refunded'), findsOneWidget);
        },
        () => client(
          sent,
          post: () async => jsonResponse({
            'success': false,
            'message': 'ai failed',
            'data': null,
            'error_code': 'AI_SERVICE_ERROR',
          }, status: 500),
        ),
      );
    });

    testWidgets('a superseded analysis that was cleared says so and runs '
        'nothing; another run asks again', (tester) async {
      final sent = <String>[];
      var posts = 0;
      await http.runWithClient(
        () async {
          await openPicker(tester);
          await agreeToAnalyze(tester);
          expect(sent, ['GET', 'POST', 'GET']);
          expect(find.textContaining('were cleared'), findsOneWidget);
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pumpAndSettle();
          expect(find.text('Get AI Suggestions'), findsOneWidget);

          await tester.tap(find.text('Get AI Suggestions'));
          await tester.pumpAndSettle();
          expect(find.text('Get Packing Suggestions?'), findsOneWidget);
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
          expect(sent.where((m) => m == 'POST'), hasLength(1));
        },
        () => client(
          sent,
          post: () async => posts++ == 0
              ? jsonResponse({
                  'success': false,
                  'message': 'superseded',
                  'data': null,
                  'error_code': 'TRIP_PACKING_ANALYSIS_SUPERSEDED',
                }, status: 409)
              : jsonResponse(envelope(analysisJson)),
        ),
      );
    });

    testWidgets('a trip edited mid-analysis says so', (tester) async {
      final sent = <String>[];
      await http.runWithClient(
        () async {
          await openPicker(tester);
          await agreeToAnalyze(tester);
          expect(sent, ['GET', 'POST']);
          expect(find.textContaining('trip changed'), findsOneWidget);
        },
        () => client(
          sent,
          post: () async => jsonResponse({
            'success': false,
            'message': 'changed',
            'data': null,
            'error_code': 'TRIP_CHANGED_DURING_PACKING',
          }, status: 409),
        ),
      );
    });

    testWidgets('an analysis landing after the user left still refreshes '
        'the cached one', (tester) async {
      final sent = <String>[];
      final reply = Completer<http.Response>();
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TripGarmentSelectionPage(
                      tripId: 7,
                      garments: [_garment(1, GarmentCategory.socks)],
                      initiallySelectedIds: const {},
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Get AI Suggestions'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Analyze for 4 Points'));
        // Not pumpAndSettle: the spinner never settles, and fake time would
        // run past the request's timeout.
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(sent, ['GET', 'POST']);

        // Back closes the overlay, then leaves the picker.
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(TripGarmentSelectionPage), findsNothing);

        reply.complete(jsonResponse(envelope(analysisJson)));
        await tester.pump();
        await tester.pump();

        final container = ProviderScope.containerOf(
          tester.element(find.text('open')),
        );
        final stored = await container.read(tripSuggestionProvider(7).future);
        expect(stored, isNotNull);
        expect(sent, ['GET', 'POST', 'GET']);
      }, () => client(sent, post: () => reply.future, storedAfterPost: true));
    });
  });
}
