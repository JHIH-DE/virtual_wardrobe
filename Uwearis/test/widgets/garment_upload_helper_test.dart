import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/data/image_edit_result.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/common/overlays/loading_overlay.dart';
import 'package:uwearis/features/widgets/garment/garment_upload_helper.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';
import '../helpers/points_fixture.dart';
import '../helpers/widget_harness.dart';

/// Real file I/O (the multipart upload) only advances outside fake async,
/// and each step's callback then needs a pump; a few rounds cover it.
Future<void> driveIo(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  setUp(setUpFakeAuth);

  late File photo;
  setUp(() {
    final dir = Directory.systemTemp.createTempSync('upload_helper');
    photo = File('${dir.path}/photo.jpg')..writeAsBytesSync([0xFF, 0xD8]);
    addTearDown(() => dir.deleteSync(recursive: true));
  });

  /// The analysis is started from a pushed page, so a stray extra pop of
  /// the overlay's navigator would show up as that page disappearing.
  Future<Future<ImageEditResult?>> Function() harness(WidgetTester tester) {
    return () async {
      late Future<ImageEditResult?> result;
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (pageContext) => Scaffold(
                  body: TextButton(
                    onPressed: () => result = GarmentUploadHelper.analyzePhoto(
                      pageContext,
                      photo.path,
                    ),
                    child: const Text('Analyze'),
                  ),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Analyze'));
      await tester.pump();
      await driveIo(tester);
      return result;
    };
  }

  MockClient gatedClient(List<Completer<void>> gates) {
    return MockClient((request) async {
      if (isPointsSummaryPath(request.url.path)) return pointsSummaryResponse();
      final gate = Completer<void>();
      gates.add(gate);
      await gate.future;
      return jsonResponse(
        envelope({
          'metadata': {'category': 'Top', 'sub_category': 'Tee'},
          'processed_image_base64': '',
        }),
      );
    });
  }

  Future<void> landReply(WidgetTester tester, Completer<void> gate) async {
    gate.complete();
    await driveIo(tester);
  }

  testWidgets('Cancel returns null at once; the late reply is ignored and '
      'pops nothing else', (tester) async {
    final gates = <Completer<void>>[];
    await http.runWithClient(() async {
      final result = await harness(tester)();
      expect(find.byType(LoadingOverlay), findsOneWidget);
      expect(gates, hasLength(1));

      ImageEditResult? value = ImageEditResult(imagePath: 'unset');
      unawaited(result.then((r) => value = r));
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(find.byType(LoadingOverlay), findsNothing);
      expect(value, isNull);

      await landReply(tester, gates.single);
      expect(find.text('Analyze'), findsOneWidget);
      expect(value, isNull);
    }, () => gatedClient(gates));
  });

  testWidgets('system back cancels like the Cancel button', (tester) async {
    final gates = <Completer<void>>[];
    await http.runWithClient(() async {
      final result = await harness(tester)();

      ImageEditResult? value = ImageEditResult(imagePath: 'unset');
      unawaited(result.then((r) => value = r));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(LoadingOverlay), findsNothing);
      expect(find.text('Analyze'), findsOneWidget);
      expect(value, isNull);

      await landReply(tester, gates.single);
      expect(find.text('Analyze'), findsOneWidget);
      expect(value, isNull);
    }, () => gatedClient(gates));
  });

  testWidgets('without Cancel, the reply closes the overlay and is returned', (
    tester,
  ) async {
    final gates = <Completer<void>>[];
    await http.runWithClient(() async {
      final result = await harness(tester)();

      ImageEditResult? value;
      unawaited(result.then((r) => value = r));
      await landReply(tester, gates.single);
      expect(find.byType(LoadingOverlay), findsNothing);
      expect(find.text('Analyze'), findsOneWidget);
      expect(value?.analysisData?['sub_category'], 'Tee');
    }, () => gatedClient(gates));
  });

  group('analysis failed', () {
    /// The first analyze-instant fails (500); later ones succeed.
    MockClient failingOnce(List<http.Request> requests) {
      return MockClient((request) async {
        if (isPointsSummaryPath(request.url.path)) {
          return pointsSummaryResponse();
        }
        requests.add(request);
        if (requests.length == 1) {
          return jsonResponse({
            'success': false,
            'message': 'boom',
            'data': null,
            'error_code': 'INTERNAL_SERVER_ERROR',
          }, status: 500);
        }
        return jsonResponse(
          envelope({
            'metadata': {'category': 'Top', 'sub_category': 'Tee'},
            'processed_image_base64': '',
          }),
        );
      });
    }

    testWidgets(
      'offers Retry; retrying analyzes again and returns the result',
      (tester) async {
        final requests = <http.Request>[];
        await http.runWithClient(() async {
          final result = await harness(tester)();
          expect(find.text("Couldn't analyze this photo"), findsOneWidget);

          ImageEditResult? value;
          unawaited(result.then((r) => value = r));
          await tester.tap(find.text('Retry'));
          await tester.pump();
          await driveIo(tester);

          expect(requests, hasLength(2));
          expect(value?.analysisData?['sub_category'], 'Tee');
          expect(find.text('Analyze'), findsOneWidget);
        }, () => failingOnce(requests));
      },
    );

    testWidgets('cancelling the Retry prompt returns null without retrying', (
      tester,
    ) async {
      final requests = <http.Request>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();

        ImageEditResult? value = ImageEditResult(imagePath: 'unset');
        unawaited(result.then((r) => value = r));
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();

        expect(requests, hasLength(1));
        expect(value, isNull);
        expect(find.text('Analyze'), findsOneWidget);
      }, () => failingOnce(requests));
    });
  });

  group('flat-lay offer (worn photo)', () {
    setUp(() {
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => Directory.systemTemp.path,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    });

    // A 1x1 transparent PNG: what /flat-lay sends back.
    const flatLayPng =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

    MockClient backend(
      List<String> calls, {
      int balance = 40,
      http.Response Function()? flatLay,
    }) {
      return MockClient((request) async {
        final path = request.url.path;
        calls.add('${request.method} ${path.split('/api/v1').last}');
        if (path.endsWith('/analyze-instant')) {
          return jsonResponse(
            envelope({
              'metadata': {'category': 'Top', 'sub_category': 'Tee'},
              'processed_image_base64': '',
              'is_worn_on_person': true,
              'flat_lay_available': true,
              'flat_lay_token': 'tok',
              'analysis_token': 'tok',
            }),
          );
        }
        if (path.endsWith('/points')) {
          return jsonResponse(
            envelope(
              pointsSummaryJson(
                balance: balance,
                costs: const {'flat_lay': 15},
              ),
            ),
          );
        }
        if (path.endsWith('/flat-lay/tok') && request.method == 'POST') {
          return flatLay?.call() ??
              jsonResponse(envelope({'processed_image_base64': flatLayPng}));
        }
        if (path.endsWith('/flat-lay/tok') && request.method == 'DELETE') {
          return jsonResponse(envelope(null));
        }
        return jsonResponse(envelope({}));
      });
    }

    Future<ImageEditResult?> settle(
      WidgetTester tester,
      Future<ImageEditResult?> result, [
      List<String> calls = const [],
    ]) async {
      ImageEditResult? value;
      var done = false;
      unawaited(
        result.then((r) {
          value = r;
          done = true;
        }),
      );
      for (var i = 0; i < 20 && !done; i++) {
        await driveIo(tester);
        // Fires the 409 retry's delay, a fake-clock timer.
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(done, isTrue, reason: 'calls: $calls');
      return value;
    }

    testWidgets('asks with the cost and balance; Create returns the flat-lay '
        'instead of the original cut-out', (tester) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        expect(find.text('Create a Flat-Lay Photo?'), findsOneWidget);
        expect(
          find.textContaining('It uses 15 points (you have 40)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Create for 15 Points'));
        await tester.pump();
        final value = await settle(tester, result);

        expect(calls, contains('POST /garments/flat-lay/tok'));
        expect(calls, isNot(contains('DELETE /garments/flat-lay/tok')));
        expect(value?.imagePath, isNot(photo.path));
        expect(value?.imagePath, endsWith('.webp'));
        expect(value?.analysisData?['sub_category'], 'Tee');
        expect(value?.analysisToken, 'tok');
        expect(find.text('Analyze'), findsOneWidget);
      }, () => backend(calls));
    });

    testWidgets('the screen closing before the offer shows drops the kept '
        'photo', (tester) async {
      final calls = <String>[];
      final pointsGate = Completer<void>();
      final client = MockClient((request) async {
        final path = request.url.path;
        calls.add('${request.method} ${path.split('/api/v1').last}');
        if (path.endsWith('/points')) {
          await pointsGate.future;
          return jsonResponse(
            envelope(pointsSummaryJson(costs: const {'flat_lay': 15})),
          );
        }
        return jsonResponse(envelope(null));
      });
      await http.runWithClient(() async {
        Future<Object?>? offer;
        await pumpApp(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (pageContext) => Scaffold(
                    body: TextButton(
                      onPressed: () => offer = GarmentUploadHelper.offerFlatLay(
                        pageContext,
                        'tok',
                        target: FlatLayOfferTarget.savedGarment,
                      ),
                      child: const Text('Offer'),
                    ),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Offer'));
        await tester.pump();

        Navigator.of(tester.element(find.text('Offer'))).pop();
        await tester.pumpAndSettle();
        pointsGate.complete();
        await driveIo(tester);

        expect(await offer, isNull);
        expect(find.text('Create a Flat-Lay Photo?'), findsNothing);
        expect(calls, contains('DELETE /garments/flat-lay/tok'));
      }, () => client);
    });

    testWidgets('Use Original Photo drops the kept photo and charges nothing', (
      tester,
    ) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        await tester.tap(find.text('Use Original Photo'));
        await tester.pump();
        final value = await settle(tester, result);

        expect(value?.imagePath, photo.path);
        // Declining only ends the flat-lay; the original is still kept on save.
        expect(value?.analysisToken, 'tok');
        expect(calls, contains('DELETE /garments/flat-lay/tok'));
        expect(calls, isNot(contains('POST /garments/flat-lay/tok')));
      }, () => backend(calls));
    });

    testWidgets('not enough points: explains, keeps the original, never asks '
        'to create', (tester) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        expect(
          find.textContaining('needs 15 points and you have 5'),
          findsOneWidget,
        );
        expect(find.text('Create for 15 Points'), findsNothing);

        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        final value = await settle(tester, result);

        expect(value?.imagePath, photo.path);
        expect(calls, contains('DELETE /garments/flat-lay/tok'));
        expect(calls, isNot(contains('POST /garments/flat-lay/tok')));
      }, () => backend(calls, balance: 5));
    });

    testWidgets('a 409 in progress is retried with the same token until the '
        'flat-lay arrives', (tester) async {
      final calls = <String>[];
      var flatLayAttempts = 0;
      final previousDelay = GarmentService.flatLayRetryDelay;
      GarmentService.flatLayRetryDelay = Duration.zero;
      addTearDown(() => GarmentService.flatLayRetryDelay = previousDelay);
      await http.runWithClient(
        () async {
          final result = await harness(tester)();
          await driveIo(tester);
          await tester.tap(find.text('Create for 15 Points'));
          await tester.pump();
          final value = await settle(tester, result, calls);

          expect(
            calls.where((c) => c == 'POST /garments/flat-lay/tok'),
            hasLength(2),
          );
          expect(value?.imagePath, endsWith('.webp'));
        },
        () => backend(
          calls,
          flatLay: () => ++flatLayAttempts == 1
              ? jsonResponse({
                  'success': false,
                  'message': 'busy',
                  'data': null,
                  'error_code': 'FLAT_LAY_IN_PROGRESS',
                }, status: 409)
              : jsonResponse(envelope({'processed_image_base64': flatLayPng})),
        ),
      );
    });

    testWidgets('a failed flat-lay says the points were refunded and keeps '
        'the original', (tester) async {
      final calls = <String>[];
      await http.runWithClient(
        () async {
          final result = await harness(tester)();
          await driveIo(tester);
          await tester.tap(find.text('Create for 15 Points'));
          await tester.pump();
          await driveIo(tester);
          expect(
            find.text(
              "Couldn't create the flat-lay. Your points were refunded, so "
              'the original photo will be used.',
            ),
            findsOneWidget,
          );
          await tester.tap(find.byKey(AppDialog.dismissButtonKey));
          await tester.pump();
          final value = await settle(tester, result);

          expect(value?.imagePath, photo.path);
          expect(calls, contains('DELETE /garments/flat-lay/tok'));
        },
        () => backend(
          calls,
          flatLay: () => jsonResponse({
            'success': false,
            'message': 'failed',
            'data': null,
            'error_code': 'FLAT_LAY_FAILED',
          }, status: 500),
        ),
      );
    });
  });

  group('daily free analyses used up', () {
    /// analyze-instant charges 2 points; after it, /points says so.
    MockClient backend(
      List<String> calls, {
      required int balance,
      bool wornPhoto = false,
    }) {
      var analyzed = false;
      return MockClient((request) async {
        final path = request.url.path;
        calls.add('${request.method} ${path.split('/api/v1').last}');
        if (path.endsWith('/points')) {
          return jsonResponse(
            envelope(
              pointsSummaryJson(
                balance: analyzed ? balance - 2 : balance,
                costs: const {'garment_analysis': 2, 'flat_lay': 15},
                freePerDay: const {'garment_analysis': 3},
                freeLeftToday: const {'garment_analysis': 0},
              ),
            ),
          );
        }
        if (path.endsWith('/analyze-instant')) {
          analyzed = true;
          return jsonResponse(
            envelope({
              'metadata': {'category': 'Top', 'sub_category': 'Tee'},
              'processed_image_base64': '',
              if (wornPhoto) ...{
                'flat_lay_available': true,
                'flat_lay_token': 'tok',
              },
            }),
          );
        }
        return jsonResponse(envelope(null));
      });
    }

    testWidgets('asks with the cost first; confirming analyzes', (
      tester,
    ) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        expect(
          find.textContaining('This analysis uses 2 points (you have 40)'),
          findsOneWidget,
        );
        expect(calls, isNot(contains('POST /garments/analyze-instant')));

        ImageEditResult? value;
        unawaited(result.then((r) => value = r));
        await tester.tap(find.text('Analyze for 2 Points'));
        await tester.pump();
        await driveIo(tester);
        expect(calls, contains('POST /garments/analyze-instant'));
        expect(value?.analysisData?['sub_category'], 'Tee');
      }, () => backend(calls, balance: 40));
    });

    testWidgets('declining sends nothing', (tester) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        expect(await result, isNull);
        expect(calls, isNot(contains('POST /garments/analyze-instant')));
      }, () => backend(calls, balance: 40));
    });

    testWidgets('not enough points: says so and sends nothing', (tester) async {
      final calls = <String>[];
      await http.runWithClient(() async {
        final result = await harness(tester)();
        await driveIo(tester);
        expect(
          find.textContaining('an analysis needs 2 points. You have 1.'),
          findsOneWidget,
        );
        expect(find.text('Analyze for 2 Points'), findsNothing);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pump();
        expect(await result, isNull);
        expect(calls, isNot(contains('POST /garments/analyze-instant')));
      }, () => backend(calls, balance: 1));
    });

    testWidgets('the flat-lay offer uses the balance after the analysis '
        'charge', (tester) async {
      final calls = <String>[];
      // One client for the whole test: it remembers the charge.
      final client = backend(calls, balance: 16, wornPhoto: true);
      await http.runWithClient(() async {
        await harness(tester)();
        await driveIo(tester);
        await tester.tap(find.text('Analyze for 2 Points'));
        await tester.pump();
        await driveIo(tester);
        // 16 before the analysis, 14 after: 15 is no longer affordable.
        expect(
          find.textContaining('needs 15 points and you have 14'),
          findsOneWidget,
        );
        expect(find.text('Create for 15 Points'), findsNothing);
      }, () => client);
    });
  });
}
