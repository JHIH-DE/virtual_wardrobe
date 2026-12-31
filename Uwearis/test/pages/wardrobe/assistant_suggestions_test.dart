import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/core/utils/user_acknowledgement.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/features/pages/common/login_page.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_strip.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';

import '../../helpers/assistant_fakes.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/fake_image_picker.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

const _garment = AssistantGarmentAttachment(
  AssistantGarment(id: 12, name: 'Shirt'),
);

AssistantSuggestion _suggestion(String text) => AssistantSuggestion(text: text);

void main() {
  setUpAll(loadAppFont);
  late FakeAssistantService fake;

  setUp(() {
    setUpFakeAuth();
    fake = FakeAssistantService();
    AssistantChatNotifier.service = () => fake;
    AssistantChatNotifier.readDeviceContext = () async =>
        (timezone: null, latitude: null, longitude: null);
  });

  Future<void> run(Future<void> Function() body) => http.runWithClient(
    body,
    () => MockClient(
      (_) async =>
          jsonResponse({'error_code': 'X', 'message': 'x'}, status: 404),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> pumpAssistant(
    WidgetTester tester, {
    AssistantAttachment? attachment,
    bool settled = true,
  }) async {
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      AssistantPage(initialAttachment: attachment),
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
        garmentsProvider.overrideWith(() => SeededGarmentsNotifier(const [])),
      ],
    );
    if (settled) await settle(tester);
  }

  void removeAttachment(WidgetTester tester) {
    final strip = tester.widget<AssistantAttachmentStrip>(
      find.byType(AssistantAttachmentStrip),
    );
    strip.onRemove(strip.attachments.first);
  }

  testWidgets('a blank conversation asks once; a tap sends the question and '
      'keeps what is typed', (tester) async {
    await run(() async {
      fake.onSuggestions = (_) async => [_suggestion('What to wear today?')];
      await pumpAssistant(tester);
      expect(fake.suggestionReads, hasLength(1));

      await tester.enterText(find.byType(TextField), 'draft');
      await tester.tap(find.text('What to wear today?'));
      await settle(tester);
      expect(fake.sends.single.text, 'What to wear today?');
      expect(find.text('draft'), findsOneWidget);
      // Now the message's own bubble.
      expect(find.text('What to wear today?'), findsOneWidget);
      expect(find.text('Add a garment'), findsNothing);
      expect(fake.suggestionReads, hasLength(1));
    });
  });

  testWidgets('a conversation with messages shows none until New chat', (
    tester,
  ) async {
    await run(() async {
      fake.onSuggestions = (_) async => [_suggestion('Q')];
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [assistantMessage(1, AssistantRole.user)];
      await pumpAssistant(tester);
      expect(fake.suggestionReads, isEmpty);

      await tester.tap(find.byTooltip('New chat'));
      await settle(tester);
      expect(fake.suggestionReads, hasLength(1));
      expect(find.text('Q'), findsOneWidget);
    });
  });

  testWidgets('Ask Uwearis asks about its item first, and sends it with the '
      'question', (tester) async {
    await run(() async {
      fake.onSuggestions = (_) async => [_suggestion('How do I style this?')];
      await pumpAssistant(tester, attachment: _garment);
      expect(fake.suggestionReads, [
        [_garment],
      ]);
      await tester.tap(find.text('How do I style this?'));
      await settle(tester);
      expect(fake.sentAttachments.single, [_garment]);
      expect(find.byTooltip('Remove'), findsNothing);
    });
  });

  testWidgets('removing the attachment asks again after a pause; until then '
      "the old questions can't be sent", (tester) async {
    await run(() async {
      final second = Completer<List<AssistantSuggestion>>();
      fake.onSuggestions = (n) =>
          n == 1 ? Future.value([_suggestion('This one?')]) : second.future;
      await pumpAssistant(tester, attachment: _garment);

      removeAttachment(tester);
      await tester.pump(const Duration(milliseconds: 200));
      expect(fake.suggestionReads, hasLength(1));
      await tester.tap(find.text('This one?'), warnIfMissed: false);
      await settle(tester);
      expect(fake.sends, isEmpty);
      expect(fake.suggestionReads, [
        [_garment],
        isEmpty,
      ]);

      second.complete([_suggestion('Today?')]);
      await settle(tester);
      expect(find.text('This one?'), findsNothing);
      expect(find.text('Today?'), findsOneWidget);
    });
  });

  testWidgets('a reply about earlier attachments is dropped', (tester) async {
    await run(() async {
      final first = Completer<List<AssistantSuggestion>>();
      fake.onSuggestions = (n) =>
          n == 1 ? first.future : Future.value([_suggestion('New')]);
      await pumpAssistant(tester, attachment: _garment);
      removeAttachment(tester);
      await settle(tester);
      first.complete([_suggestion('Old')]);
      await settle(tester);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Old'), findsNothing);
    });
  });

  testWidgets('a tap just as they appear sends nothing', (tester) async {
    await run(() async {
      final reply = Completer<List<AssistantSuggestion>>();
      fake.onSuggestions = (_) => reply.future;
      await pumpAssistant(tester);
      reply.complete([_suggestion('Q')]);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Q'));
      await settle(tester);
      expect(fake.sends, isEmpty);
      await tester.tap(find.text('Q'));
      await settle(tester);
      expect(fake.sends, hasLength(1));
    });
  });

  testWidgets('a failed read leaves the page as it is', (tester) async {
    await run(() async {
      fake.onSuggestions = (_) async =>
          throw assistantApiError(500, 'INTERNAL_SERVER_ERROR');
      await pumpAssistant(tester);
      expect(find.text('Add a garment'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(fake.suggestionReads, hasLength(1));
    });
  });

  testWidgets('declining AI consent sends nothing and keeps the attachment', (
    tester,
  ) async {
    UserAcknowledgement.debugGrantedOverride = false;
    addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
    await run(() async {
      fake.onSuggestions = (_) async => [_suggestion('Q')];
      await pumpAssistant(tester, attachment: _garment);
      await tester.tap(find.text('Q'));
      await settle(tester);
      await tester.tap(find.text('Not Now'));
      await settle(tester);
      expect(fake.sends, isEmpty);
      expect(find.byType(AssistantAttachmentStrip), findsOneWidget);
      expect(find.text('Q'), findsOneWidget);
    });
  });

  group('a photo', () {
    late FakeImagePicker picker;

    setUp(() {
      final original = ImagePickerPlatform.instance;
      picker = FakeImagePicker()..next = '/tmp/picked.jpg';
      ImagePickerPlatform.instance = picker;
      addTearDown(() => ImagePickerPlatform.instance = original);
      fake.onSuggestions = (n) async => [_suggestion('Q$n')];
    });

    Future<void> addPhoto(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Add to message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Photos'));
      // Short of the 300ms pause before asking.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
    }

    List<int?> askedIds() => [
      for (final a in fake.suggestionReads.last)
        (a as AssistantPhotoAttachment).id,
    ];

    testWidgets('is asked about once, when it is up', (tester) async {
      await run(() async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        expect(fake.uploads, hasLength(1));
        expect(fake.suggestionReads, hasLength(1));
        // The opening ones no longer fit, and can't be sent.
        await tester.tap(find.text('Q1'));
        await settle(tester);
        expect(fake.sends, isEmpty);

        upload.complete(const AssistantPhotoAttachment.uploaded(id: 7));
        await settle(tester);
        expect(askedIds(), [7]);
        expect(find.text('Q2'), findsOneWidget);
        await tester.pump(const Duration(seconds: 10));
        expect(fake.suggestionReads, hasLength(2));
      });
    });

    testWidgets('slow to upload gets the general questions first, then ones '
        'about it', (tester) async {
      await run(() async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        expect(fake.suggestionReads, hasLength(1));
        await tester.pump(const Duration(seconds: 4));
        await settle(tester);
        expect(fake.uploads, ['/tmp/picked.jpg']);
        expect(askedIds(), [null]);
        expect(find.text('Q2'), findsOneWidget);

        final about = Completer<List<AssistantSuggestion>>();
        fake.onSuggestions = (_) => about.future;
        upload.complete(
          const AssistantPhotoAttachment.uploaded(
            id: 7,
            path: '/tmp/picked.jpg',
          ),
        );
        await settle(tester);
        expect(askedIds(), [7]);
        expect(find.text('Q2'), findsOneWidget);

        about.complete([_suggestion('Which size?')]);
        await settle(tester);
        expect(find.text('Q2'), findsNothing);
        await tester.tap(find.text('Which size?'));
        await settle(tester);
        expect(fake.sentAttachments.single.single.toJson()?['id'], 7);
        expect(fake.uploads, hasLength(1));
      });
    });

    testWidgets('still being looked at asks once more, only once', (
      tester,
    ) async {
      await run(() async {
        fake.imagesPending = (n) => n > 1;
        await pumpAssistant(tester);
        await addPhoto(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(askedIds(), [1]);
        expect(fake.suggestionReads, hasLength(2));
        expect(find.text('Q2'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1100));
        expect(fake.suggestionReads, hasLength(2));

        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(fake.suggestionReads, hasLength(3));
        expect(askedIds(), [1]);
        expect(find.text('Q3'), findsOneWidget);

        await tester.pump(const Duration(seconds: 10));
        expect(fake.suggestionReads, hasLength(3));
      });
    });

    testWidgets("asking once more that fails keeps the questions", (
      tester,
    ) async {
      await run(() async {
        fake.imagesPending = (n) => n == 2;
        fake.onSuggestions = (n) async =>
            n == 3 ? throw Exception('offline') : [_suggestion('Q$n')];
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        await settle(tester);
        expect(fake.suggestionReads, hasLength(3));
        expect(find.text('Q2'), findsOneWidget);
      });
    });

    testWidgets('sending or removing it asks no more about it', (tester) async {
      await run(() async {
        fake.imagesPending = (n) => n > 1;
        await pumpAssistant(tester);
        await addPhoto(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 500));
        removeAttachment(tester);
        await settle(tester);
        await settle(tester);
        expect(fake.suggestionReads.map((a) => a.length), [0, 1, 0, 0]);

        await addPhoto(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 500));
        final reads = fake.suggestionReads.length;
        await tester.tap(find.text('Q$reads'));
        await settle(tester);
        await settle(tester);
        expect(fake.sends, hasLength(1));
        expect(fake.suggestionReads, hasLength(reads));
      });
    });

    testWidgets('removed while it uploads stays out', (tester) async {
      await run(() async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await pumpAssistant(tester);
        await addPhoto(tester);
        removeAttachment(tester);
        upload.complete(const AssistantPhotoAttachment.uploaded(id: 7));
        await settle(tester);
        expect(find.byType(AssistantAttachmentStrip), findsNothing);
        expect(fake.suggestionReads.last, isEmpty);
      });
    });

    testWidgets('failing to upload says nothing, and goes with its message', (
      tester,
    ) async {
      await run(() async {
        fake.onUpload = (n, path) async => n == 1
            ? throw Exception('PUT failed')
            : AssistantPhotoAttachment.uploaded(id: n, path: path);
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        expect(fake.uploads, hasLength(1));
        expect(fake.suggestionReads, hasLength(2));
        expect(find.byType(AssistantAttachmentStrip), findsOneWidget);

        await tester.tap(find.text('Q2'));
        await settle(tester);
        expect(fake.uploads, hasLength(2));
        expect(fake.sentAttachments.single.single.toJson()?['id'], 2);
      });
    });

    testWidgets('whose upload ends the session while the questions wait for '
        'it asks nothing', (tester) async {
      await run(() async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        upload.completeError(SessionChangedException());
        await tester.pump(const Duration(seconds: 10));
        expect(fake.suggestionReads, hasLength(1));
      });
    });

    testWidgets('failing to upload is not tried again with the next one', (
      tester,
    ) async {
      await run(() async {
        fake.onUpload = (n, path) async => path == '/tmp/picked.jpg'
            ? throw Exception('PUT failed')
            : AssistantPhotoAttachment.uploaded(id: n, path: path);
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        for (final path in ['/tmp/2.jpg', '/tmp/3.jpg']) {
          picker.next = path;
          await addPhoto(tester);
          await settle(tester);
        }
        expect(fake.uploads, ['/tmp/picked.jpg', '/tmp/2.jpg', '/tmp/3.jpg']);
        expect(askedIds(), [null, 2, 3]);
      });
    });

    testWidgets('whose upload ends the session asks nothing more', (
      tester,
    ) async {
      await run(() async {
        final first = Completer<AssistantPhotoAttachment>();
        final second = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (n, _) => n == 1 ? first.future : second.future;
        await pumpAssistant(tester);
        await addPhoto(tester);
        picker.next = '/tmp/second.jpg';
        await addPhoto(tester);
        await settle(tester);
        await tester.pump(const Duration(seconds: 4));
        await settle(tester);
        // Up since the last read, so there would be something to ask.
        first.complete(const AssistantPhotoAttachment.uploaded(id: 1));
        await settle(tester);
        final reads = fake.suggestionReads.length;
        expect(askedIds(), [null, null]);

        second.completeError(AuthExpiredException());
        await settle(tester);
        expect(find.text('Session Expired'), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await settle(tester);
        expect(find.byType(LoginPage), findsOneWidget);
        expect(fake.suggestionReads, hasLength(reads));
      });
    });

    testWidgets("isn't uploaded once AI consent is declined, nor asked about "
        'again, until its message is sent', (tester) async {
      UserAcknowledgement.debugGrantedOverride = false;
      addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
      await run(() async {
        await pumpAssistant(tester);
        await addPhoto(tester);
        await settle(tester);
        await tester.tap(find.text('Not Now'));
        await settle(tester);
        await addPhoto(tester);
        await settle(tester);
        expect(find.text('Not Now'), findsNothing);
        expect(fake.uploads, isEmpty);
        expect(askedIds(), [null, null]);

        UserAcknowledgement.debugGrantedOverride = true;
        await tester.tap(find.text('Q${fake.suggestionReads.length}'));
        await settle(tester);
        expect(fake.uploads, hasLength(2));
        expect(fake.sentAttachments.single, hasLength(2));
      });
    });
  });

  group('in a conversation with messages', () {
    final question = find.widgetWithText(PillButton, 'What goes with this?');

    String typed(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    setUp(() {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [assistantMessage(1, AssistantRole.user)];
      fake.onSuggestions = (_) async => [_suggestion('What goes with this?')];
    });

    testWidgets('an attachment offers questions; a tap fills the field, and '
        'only Send sends it', (tester) async {
      await run(() async {
        await pumpAssistant(tester, attachment: _garment);
        expect(fake.suggestionReads, [
          [_garment],
        ]);
        expect(find.byTooltip('Send'), findsNothing);

        await tester.tap(question);
        await settle(tester);
        expect(typed(tester), 'What goes with this?');
        expect(question, findsNothing);
        expect(fake.sends, isEmpty);

        await tester.tap(find.byTooltip('Send'));
        await settle(tester);
        expect(fake.sends.single.text, 'What goes with this?');
        expect(fake.sentAttachments.single, [_garment]);
        expect(question, findsNothing);
        expect(fake.suggestionReads, hasLength(1));
      });
    });

    testWidgets('typed text hides them, so a tap never replaces it', (
      tester,
    ) async {
      await run(() async {
        await pumpAssistant(tester, attachment: _garment);
        await tester.enterText(find.byType(TextField), 'draft');
        await settle(tester);
        expect(question, findsNothing);
        await tester.enterText(find.byType(TextField), '');
        await settle(tester);
        expect(question, findsOneWidget);
      });
    });

    testWidgets('removing the attachment removes them without asking again', (
      tester,
    ) async {
      await run(() async {
        await pumpAssistant(tester, attachment: _garment);
        removeAttachment(tester);
        await tester.pump();
        expect(question, findsNothing);
        await settle(tester);
        expect(question, findsNothing);
        expect(fake.suggestionReads, hasLength(1));
      });
    });

    testWidgets('a tap just as they appear fills nothing in, and the messages '
        "don't move", (tester) async {
      await run(() async {
        final reply = Completer<List<AssistantSuggestion>>();
        fake.onSuggestions = (_) => reply.future;
        await pumpAssistant(tester, attachment: _garment);
        final message = tester.getRect(find.text('text'));

        reply.complete([_suggestion('What goes with this?')]);
        await tester.pump();
        await tester.pump();
        expect(tester.getRect(find.text('text')), message);
        await tester.tap(question);
        await settle(tester);
        expect(typed(tester), isEmpty);

        await tester.tap(question);
        await settle(tester);
        expect(typed(tester), 'What goes with this?');
        expect(tester.getRect(find.text('text')), message);
      });
    });

    testWidgets("a double tap's second tap doesn't reach the message behind", (
      tester,
    ) async {
      await run(() async {
        fake.stored[5] = [
          for (var i = 1; i <= 40; i++)
            assistantMessage(i, AssistantRole.user, text: 'Message $i'),
        ];
        await pumpAssistant(tester, attachment: _garment);
        final spot = tester.getCenter(question);
        bool reachesList() => tester
            .hitTestOnBinding(spot)
            .path
            .any(
              (e) =>
                  e.target == tester.renderObject(find.byType(ListView).first),
            );
        await tester.tapAt(spot);
        await tester.pump();
        expect(question, findsNothing);
        expect(reachesList(), isFalse);
        await settle(tester);
        expect(reachesList(), isTrue);
      });
    });

    testWidgets('attaching keeps the field focused', (tester) async {
      await run(() async {
        await pumpAssistant(tester, attachment: _garment);
        await tester.showKeyboard(find.byType(TextField));
        removeAttachment(tester);
        await settle(tester);
        expect(tester.testTextInput.isVisible, isTrue);
      });
    });

    for (final (size, keyboard) in const [
      (Size(932, 430), 200.0),
      (Size(956, 440), 209.0),
      (Size(667, 375), 162.0),
    ]) {
      testWidgets('they give way to the field in landscape with the keyboard '
          'up: ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
        await run(() async {
          final reply = Completer<List<AssistantSuggestion>>();
          fake.onSuggestions = (_) => reply.future;
          await pumpAssistant(tester, attachment: _garment, settled: false);
          tester.view.physicalSize = size * 3;
          await settle(tester);
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 3);
          await settle(tester);
          final field = tester.getSize(find.byType(TextField));
          expect(field.height, greaterThan(20));

          reply.complete([_suggestion('What goes with this?')]);
          await settle(tester);
          expect(question, findsNothing);
          expect(tester.getSize(find.byType(TextField)), field);

          tester.view.viewInsets = FakeViewPadding.zero;
          await settle(tester);
          expect(question, findsOneWidget);
        });
      });
    }

    for (final c in layoutCases) {
      testWidgets('they fit above the bar with the keyboard up: '
          '${describeCase(c)}', (tester) async {
        await run(() async {
          await pumpAssistant(tester, attachment: _garment, settled: false);
          applyLayoutCase(tester, c, height: 667);
          tester.view.viewInsets = const FakeViewPadding(bottom: 260 * 3);
          await settle(tester);
          expect(isTruncated(tester, find.text('What goes with this?')), false);
          expect(
            tester.getRect(question).bottom,
            lessThanOrEqualTo(
              tester.getRect(find.byType(AssistantAttachmentStrip)).top,
            ),
          );
          await tester.tap(question);
          await settle(tester);
          expect(typed(tester), 'What goes with this?');
        });
      });
    }
  });

  group('questions from an earlier day', () {
    late DateTime now;

    setUp(() {
      now = DateTime(2026, 12, 31, 22);
      AssistantChatNotifier.now = () => now;
      addTearDown(() => AssistantChatNotifier.now = DateTime.now);
      fake.onSuggestions = (n) async => [_suggestion('Day $n')];
    });

    Future<void> resume(WidgetTester tester) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await settle(tester);
    }

    testWidgets('are read again on resume, the same day\'s are not', (
      tester,
    ) async {
      await run(() async {
        await pumpAssistant(tester);
        await resume(tester);
        expect(fake.suggestionReads, hasLength(1));

        now = DateTime(2027, 1, 1, 8);
        await resume(tester);
        expect(find.text('Day 1'), findsNothing);
        expect(find.text('Day 2'), findsOneWidget);
      });
    });

    testWidgets('are read again on return from another page', (tester) async {
      await run(() async {
        await pumpAssistant(tester);
        await tester.tap(find.text('Wardrobe Insights'));
        await settle(tester);
        now = DateTime(2027, 1, 1, 8);
        await tester.tap(find.byTooltip('Back'));
        await settle(tester);
        expect(find.text('Day 2'), findsOneWidget);
        expect(fake.suggestionReads, hasLength(2));
      });
    });

    testWidgets('are read again instead of sent', (tester) async {
      await run(() async {
        await pumpAssistant(tester);
        now = DateTime(2027, 1, 1, 0, 5);
        await tester.tap(find.text('Day 1'));
        await settle(tester);
        expect(fake.sends, isEmpty);
        await tester.tap(find.text('Day 2'));
        await settle(tester);
        expect(fake.sends.single.text, 'Day 2');
      });
    });
  });

  group('enlarged text', () {
    for (final c in layoutCases) {
      testWidgets('questions stay whole: ${describeCase(c)}', (tester) async {
        await run(() async {
          final zh = c.locale.languageCode == 'zh';
          final texts = zh
              ? ['今天台北市 14～22°C，該穿什麼？', '「東京五日」要帶哪些衣服？']
              : [
                  "It's 14–22°C in Taipei today. What should I wear?",
                  'What should I pack for "Five days in Tokyo"?',
                ];
          fake.onSuggestions = (_) async => [
            for (final t in texts) _suggestion(t),
          ];
          await pumpAssistant(tester, settled: false);
          applyLayoutCase(tester, c, height: 1800);
          await settle(tester);
          for (final t in texts) {
            expect(isTruncated(tester, find.text(t)), isFalse);
            expectNoBrokenWords(tester, find.text(t));
          }
        });
      });
    }
  });
}
