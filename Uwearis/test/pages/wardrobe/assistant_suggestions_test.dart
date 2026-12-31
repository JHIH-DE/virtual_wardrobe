import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/utils/user_acknowledgement.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_strip.dart';

import '../../helpers/assistant_fakes.dart';
import '../../helpers/fake_auth.dart';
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
