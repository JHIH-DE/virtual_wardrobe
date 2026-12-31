import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/utils/user_acknowledgement.dart';
import 'package:uwearis/core/utils/voice_dictation.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_history_page.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_navigation.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/pages/wardrobe/create_outfit_page.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_action_card.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_strip.dart';
import 'package:uwearis/features/widgets/agent/assistant_garment_draft_tile.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/cards/category_tag.dart';
import 'package:uwearis/features/widgets/common/nav_bar_tab.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/common/wardrobe_nav_bar.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';
import 'package:uwearis/features/widgets/outfit/outfit_card.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/assistant_fakes.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/fake_image_picker.dart';
import '../../helpers/fake_speech.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/points_fixture.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

const _reply = AssistantMessageStart(
  conversationId: 100,
  userMessageId: 10,
  messageId: 11,
  freeLeftToday: 9,
);

void main() {
  setUpAll(loadAppFont);
  late FakeAssistantService fake;
  late List<http.Request> requests;
  late List<Map<String, Object?>> historyItems;
  late http.Response Function(http.Request request) onRename;

  /// Holds a history read's reply (already read from [historyItems]).
  Completer<void>? holdHistory;

  setUp(() {
    setUpFakeAuth();
    fake = FakeAssistantService();
    AssistantChatNotifier.service = () => fake;
    AssistantChatNotifier.readDeviceContext = () async =>
        (timezone: null, latitude: null, longitude: null);
    AssistantChatNotifier.busyRetryDelay = Duration.zero;
    AssistantChatNotifier.resyncDelay = Duration.zero;
    requests = [];
    historyItems = [];
    holdHistory = null;
    onRename = (_) => jsonResponse(envelope(null));
  });

  /// Points and the history page's own reads; the chat itself uses [fake].
  MockClient backend() => MockClient((request) async {
    requests.add(request);
    final path = request.url.path;
    if (isPointsSummaryPath(path)) {
      return jsonResponse(
        envelope(
          pointsSummaryJson(
            costs: const {'assistant_message': 1},
            freePerDay: const {'assistant_message': 10},
            freeLeftToday: const {'assistant_message': 10},
          ),
        ),
      );
    }
    if (path.endsWith('/assistant/conversations') && request.method == 'GET') {
      final q = request.url.queryParameters['q'];
      final items = [
        for (final item in historyItems)
          if (q == null || '${item['title']}'.contains(q)) item,
      ];
      final page = int.parse(request.url.queryParameters['page'] ?? '1');
      await holdHistory?.future;
      return jsonResponse(
        envelope({
          'items': items.skip((page - 1) * 20).take(20).toList(),
          'total': items.length,
          'page': page,
          'size': 20,
        }),
      );
    }
    if (request.method == 'PATCH') return onRename(request);
    if (request.method == 'DELETE') {
      historyItems = [
        for (final item in historyItems)
          if (!path.endsWith('/${item['id']}')) item,
      ];
      return jsonResponse(envelope(null));
    }
    return jsonResponse({'error_code': 'X', 'message': 'x'}, status: 404);
  });

  Future<void> tapToolbar(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  Future<void> pumpAssistant(
    WidgetTester tester, {
    List<Garment> closet = const [],
    List<Outfit> outfits = const [],
    ValueChanged<WardrobeTab>? onSelectTab,
  }) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      onSelectTab == null
          ? const AssistantPage()
          : Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AssistantPage(onSelectTab: onSelectTab),
                      ),
                    ),
                    child: const Text('open assistant'),
                  ),
                ),
              ),
            ),
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(outfits)),
        garmentsProvider.overrideWith(() => SeededGarmentsNotifier(closet)),
      ],
    );
    if (onSelectTab != null) {
      await tester.tap(find.text('open assistant'));
      await tester.pumpAndSettle();
    }
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  // The input bar ignores a tap right after its button changes.
  const lateTapGuard = Duration(milliseconds: 400);

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
    await tester.pump(lateTapGuard);
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a stored conversation replaces the shortcuts, with the history '
      'and new conversation buttons and an unfinished reply marked', (
    tester,
  ) async {
    await http.runWithClient(() async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'What should I wear?'),
        assistantMessage(
          2,
          AssistantRole.model,
          text: 'A light jacket.',
          status: AssistantMessageStatus.interrupted,
        ),
      ];
      await pumpAssistant(tester);
      expect(find.text('What should I wear?'), findsOneWidget);
      expect(find.text('A light jacket.'), findsOneWidget);
      expect(find.text('Reply incomplete'), findsOneWidget);
      expect(find.text('Add a garment'), findsNothing);
      expect(find.byTooltip('10 free messages left'), findsOneWidget);
      // A conversation offers a new one; a blank one offers the old ones.
      expect(find.byTooltip('History'), findsNothing);
      await tapToolbar(tester, 'New chat');
      expect(find.text('Add a garment'), findsOneWidget);
      expect(find.byTooltip('New chat'), findsNothing);
      await tapToolbar(tester, 'History');
      expect(find.byType(AssistantHistoryPage), findsOneWidget);
    }, backend);
  });

  testWidgets('sending shows the message at once, streams the reply, and Stop '
      'replaces Send until it ends', (tester) async {
    await http.runWithClient(() async {
      var cancelled = false;
      final events = StreamController<AssistantStreamEvent>(
        onCancel: () => cancelled = true,
      );
      fake.onSend = (_, _) => events.stream;
      await pumpAssistant(tester);

      await send(tester, 'How many black tops?');
      expect(find.text('How many black tops?'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.byTooltip('Stop'), findsOneWidget);

      events.add(_reply);
      events.add(const AssistantToolStatus(label: 'Checking your closet…'));
      await tester.pump();
      expect(find.text('Checking your closet…'), findsOneWidget);
      expect(find.byTooltip('9 free messages left'), findsOneWidget);

      events.add(const AssistantTextDelta('You have 3.'));
      await tester.pump();
      expect(find.text('You have 3.'), findsOneWidget);
      expect(find.text('Checking your closet…'), findsNothing);

      await tester.pump(lateTapGuard);
      await tester.tap(find.byTooltip('Stop'));
      await tester.pumpAndSettle();
      expect(cancelled, isTrue);
      expect(find.byTooltip('Stop'), findsNothing);
    }, backend);
  });

  testWidgets('messages scroll behind the input bar, the last one clears it, '
      'and it rises with the keyboard', (tester) async {
    await http.runWithClient(() async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        for (var i = 1; i <= 30; i++)
          assistantMessage(
            i,
            i.isOdd ? AssistantRole.user : AssistantRole.model,
            text: 'Message number $i about what to wear with this blazer',
          ),
      ];
      await pumpAssistant(tester);
      final bar = find.byType(NavBarGlass);
      final list = find.byType(ListView).first;
      expect(tester.getRect(list).bottom, greaterThan(tester.getRect(bar).top));
      final last = find.textContaining('number 30 ');
      expect(tester.getRect(last).bottom, lessThan(tester.getRect(bar).top));

      await tester.drag(list, const Offset(0, 70));
      await tester.pumpAndSettle();
      expect(tester.getRect(last).overlaps(tester.getRect(bar)), isTrue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 3);
      await tester.pumpAndSettle();
      expect(tester.getRect(bar).bottom, lessThanOrEqualTo(600));
    }, backend);
  });

  testWidgets('once the free messages are used up the field shows the price', (
    tester,
  ) async {
    await http.runWithClient(() async {
      fake.onSend = (_, _) => Stream.fromIterable(const [
        AssistantMessageStart(
          conversationId: 100,
          userMessageId: 10,
          messageId: 11,
          freeLeftToday: 0,
        ),
      ]);
      await pumpAssistant(tester);
      expect(find.text('Free'), findsOneWidget);
      await send(tester, 'Hi');
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1P'), findsOneWidget);
      expect(find.byTooltip('1 point per message'), findsOneWidget);
      expect(find.text('Free'), findsNothing);
    }, backend);
  });

  testWidgets('each message of the user shows when it was sent, centred above '
      'it', (tester) async {
    await http.runWithClient(() async {
      final now = DateTime.now();
      DateTime at(int daysAgo) =>
          DateTime(now.year, now.month, now.day - daysAgo, 9, 5);
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(
          1,
          AssistantRole.user,
          text: 'Oldest',
          createdAt: DateTime(2020, 3, 4, 21, 30),
        ),
        assistantMessage(2, AssistantRole.model, createdAt: at(1)),
        assistantMessage(
          3,
          AssistantRole.user,
          text: 'Before',
          createdAt: at(1),
        ),
        assistantMessage(
          4,
          AssistantRole.user,
          text: 'Today',
          createdAt: at(0),
        ),
      ];
      await pumpAssistant(tester);
      expect(find.text('Mar 4, 2020 9:30 PM'), findsOneWidget);
      expect(find.text('Yesterday 9:05 AM'), findsOneWidget);
      final time = tester.getRect(find.text('Today 9:05 AM'));
      expect(
        time.center.dx,
        moreOrLessEquals(
          tester.getSize(find.byType(AssistantPage)).width / 2,
          epsilon: 1,
        ),
      );
      expect(time.bottom, lessThan(tester.getTopLeft(find.text('Today')).dy));

      await send(tester, 'New one');
      expect(
        find.textContaining(RegExp(r'^Today \d+:\d\d [AP]M$')),
        findsNWidgets(2),
      );
    }, backend);
  });

  testWidgets('a message\'s time in Chinese', (tester) async {
    await http.runWithClient(() async {
      final now = DateTime.now();
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(
          1,
          AssistantRole.user,
          createdAt: DateTime(now.year, now.month, now.day, 11, 40),
        ),
      ];
      await pumpAssistant(tester);
      applyLayoutCase(
        tester,
        layoutCases.firstWhere((c) => c.locale.languageCode == 'zh'),
        height: 900,
      );
      await tester.pumpAndSettle();
      expect(find.text('今天 上午 11:40'), findsOneWidget);
    }, backend);
  });

  testWidgets('a refused send shows its copy and offers Retry, which sends it '
      'again', (tester) async {
    await http.runWithClient(() async {
      fake.onSend = (n, _) => n == 1
          ? Stream.error(assistantApiError(429, 'ASSISTANT_RATE_LIMITED'))
          : Stream.fromIterable(const [_reply, assistantEnd]);
      await pumpAssistant(tester);
      await send(tester, 'hello');
      expect(
        find.text('Too many messages. Please try again later.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();
      expect(fake.sends.length, 2);
      expect(
        find.text('Too many messages. Please try again later.'),
        findsNothing,
      );
      expect(find.text('hello'), findsOneWidget);
    }, backend);
  });

  group('the keyboard closes', () {
    Future<void> openKeyboard(WidgetTester tester) async {
      await pumpAssistant(tester);
      await tester.showKeyboard(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
    }

    void seedConversation() {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'Hi'),
        assistantMessage(2, AssistantRole.model, text: 'Hello.'),
      ];
    }

    testWidgets('when a short conversation is dragged', (tester) async {
      await http.runWithClient(() async {
        seedConversation();
        await openKeyboard(tester);
        await tester.drag(find.text('Hello.'), const Offset(0, 100));
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isFalse);
      }, backend);
    });

    testWidgets('on Send, which still sends', (tester) async {
      await http.runWithClient(() async {
        seedConversation();
        await openKeyboard(tester);
        await send(tester, 'What goes with it?');
        expect(tester.testTextInput.isVisible, isFalse);
        expect(find.text('What goes with it?'), findsOneWidget);
      }, backend);
    });

    testWidgets('when another page opens, and stays closed on return', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await openKeyboard(tester);
        await tapToolbar(tester, 'History');
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(AssistantHistoryPage), findsNothing);
        expect(tester.testTextInput.isVisible, isFalse);
      }, backend);
    });
  });

  testWidgets('the first message asks for AI consent; declining keeps the '
      'text and sends nothing, agreeing sends it', (tester) async {
    UserAcknowledgement.debugGrantedOverride = null;
    SharedPreferences.setMockInitialValues({});
    addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
    final l10n = lookupAppLocalizations(const Locale('en'));
    await http.runWithClient(() async {
      fake.onSend = (_, _) => Stream.fromIterable(const [_reply, assistantEnd]);
      await pumpAssistant(tester);

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pumpAndSettle();
      await tester.pump(lateTapGuard);
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.text(l10n.aiConsentDecline));
      await tester.pumpAndSettle();
      expect(fake.sends, isEmpty);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'hello',
      );

      await tester.pump(lateTapGuard);
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.aiConsentAgree));
      await tester.pumpAndSettle();
      expect(fake.sends.single.text, 'hello');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    }, backend);
  });

  testWidgets('not enough points offers no Retry', (tester) async {
    await http.runWithClient(() async {
      fake.onSend = (_, _) =>
          Stream.error(assistantApiError(402, 'INSUFFICIENT_POINTS'));
      await pumpAssistant(tester);
      await send(tester, 'hello');
      expect(find.byIcon(LucideIcons400.circleAlert), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
    }, backend);
  });

  testWidgets('a paused assistant says so once, above a disabled field; the '
      'message only says it wasn\'t sent. Coming back lets it be retried', (
    tester,
  ) async {
    await http.runWithClient(() async {
      var paused = true;
      fake.onCreate = () async => paused
          ? throw assistantApiError(503, 'FEATURE_DISABLED')
          : const AssistantConversation(id: 100);
      fake.onSend = (_, _) => Stream.fromIterable(const [_reply, assistantEnd]);
      await pumpAssistant(tester);
      await send(tester, 'hello');
      expect(
        find.text(
          'The assistant is paused right now. You can still read your '
          'conversations.',
        ),
        findsOneWidget,
      );
      expect(find.text('Not sent'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(find.text('Retry'), findsNothing);

      paused = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(fake.sends.single.text, 'hello');
    }, backend);
  });

  group('history', () {
    testWidgets('lists conversations; a tap opens one on the assistant page', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops', 'updated_at': null},
          {'id': 6, 'title': null, 'updated_at': null},
        ];
        fake.stored[5] = [
          assistantMessage(1, AssistantRole.user, text: 'Black tops?'),
        ];
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');
        expect(find.byType(AssistantHistoryPage), findsOneWidget);
        expect(find.text('Black tops'), findsOneWidget);
        expect(find.text('New conversation'), findsOneWidget);

        await tester.tap(find.text('Black tops'));
        await tester.pumpAndSettle();
        expect(find.byType(AssistantHistoryPage), findsNothing);
        expect(find.text('Black tops?'), findsOneWidget);
      }, backend);
    });

    testWidgets('groups conversations by day and tags the open one', (
      tester,
    ) async {
      await http.runWithClient(() async {
        final now = DateTime.now();
        String at(int daysAgo) => DateTime(
          now.year,
          now.month,
          now.day - daysAgo,
          0,
          5,
        ).toUtc().toIso8601String();
        historyItems = [
          {'id': 5, 'title': 'Office look', 'updated_at': at(0)},
          {'id': 6, 'title': 'Winter coats', 'updated_at': at(0)},
          {'id': 7, 'title': 'Street style', 'updated_at': at(1)},
          {'id': 8, 'title': 'Tokyo trip', 'updated_at': at(7)},
          {'id': 9, 'title': 'Date night', 'updated_at': at(8)},
        ];
        fake.conversations.add(const AssistantConversation(id: 5));
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');

        final order = [
          'Today',
          'Office look',
          'Winter coats',
          'Yesterday',
          'Street style',
          'Past 7 days',
          'Tokyo trip',
          'Earlier',
          'Date night',
        ];
        final tops = [
          for (final text in order) tester.getTopLeft(find.text(text)).dy,
        ];
        expect(tops, [...tops]..sort());
        expect(find.widgetWithText(CategoryTag, 'Open now'), findsOneWidget);
        expect(find.text('00:05'), findsNWidgets(2));
      }, backend);
    });

    testWidgets('search asks the backend once typing pauses; clearing shows '
        'everything again', (tester) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops'},
          {'id': 6, 'title': 'Tokyo trip'},
        ];
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');
        Iterable<String?> searches() => requests
            .where((r) => r.url.path.endsWith('/assistant/conversations'))
            .map((r) => r.url.queryParameters['q']);

        final field = find.byType(TextField).last;
        await tester.enterText(field, 'Tok');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.enterText(field, ' Tokyo ');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(searches(), [null, 'Tokyo']);
        expect(find.text('Tokyo trip'), findsOneWidget);
        expect(find.text('Black tops'), findsNothing);

        await tester.enterText(field, 'nothing');
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(find.text('No matching conversations.'), findsOneWidget);

        await tester.tap(find.byTooltip('Clear'));
        await tester.pumpAndSettle();
        expect(find.text('Black tops'), findsOneWidget);
        expect(find.text('Tokyo trip'), findsOneWidget);
      }, backend);
    });

    testWidgets('a swipe renames a conversation; a failure puts the old name '
        'back and offers Retry', (tester) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops'},
        ];
        onRename = (_) =>
            jsonResponse({'error_code': 'X', 'message': 'x'}, status: 500);
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');

        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Dark tops');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Black tops'), findsOneWidget);
        expect(find.text('Dark tops'), findsNothing);

        onRename = (_) =>
            jsonResponse(envelope({'id': 5, 'title': 'Dark tops'}));
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.text('Dark tops'), findsOneWidget);

        final rename = requests.where((r) => r.method == 'PATCH').last;
        expect(rename.url.path, endsWith('/assistant/conversations/5'));
        expect(rename.body, '{"title":"Dark tops"}');
      }, backend);
    });

    testWidgets('a read from before a delete doesn\'t bring the row back', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops'},
          {'id': 6, 'title': 'Tokyo trip'},
        ];
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');

        final oldRead = holdHistory = Completer<void>();
        await tester.fling(find.text('Tokyo trip'), const Offset(0, 400), 1000);
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 300));
        }
        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        holdHistory = null;
        historyItems = [
          {'id': 6, 'title': 'Tokyo trip'},
        ];
        await tester.tap(find.text('Delete').last);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(requests.where((r) => r.method == 'DELETE'), hasLength(1));

        oldRead.complete();
        await tester.pumpAndSettle();
        expect(find.text('Black tops'), findsNothing);
        expect(find.text('Tokyo trip'), findsOneWidget);
      }, backend);
    });

    testWidgets('after a delete the next page skips no conversation', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          for (var i = 1; i <= 45; i++) {'id': i, 'title': 'Chat #$i.'},
        ];
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');
        await tester.drag(find.text('Chat #2.'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();

        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(ListView).last, const Offset(0, -900));
          await tester.pumpAndSettle();
        }
        for (var i = 1; i <= 45; i++) {
          expect(
            find.text('Chat #$i.', skipOffstage: false),
            i == 2 ? findsNothing : findsOneWidget,
            reason: 'conversation $i',
          );
        }
      }, backend);
    });

    testWidgets('renaming a conversation deleted elsewhere drops its row, '
        'without Retry', (tester) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops'},
        ];
        onRename = (_) => jsonResponse({
          'error_code': 'ASSISTANT_CONVERSATION_NOT_FOUND',
          'message': 'x',
        }, status: 404);
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');
        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, 'Dark tops');
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.text('This conversation has been deleted.'),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsNothing);
        expect(find.text('Black tops'), findsNothing);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }, backend);
    });

    testWidgets('a new name is capped in code points, as the backend counts', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops'},
        ];
        onRename = (_) => jsonResponse(envelope({'id': 5, 'title': 'Flags'}));
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');
        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.edit_outlined));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, '🇹🇼' * 35);
        await tester.pump();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        final rename = requests.where((r) => r.method == 'PATCH').single;
        final sent = (jsonDecode(rename.body) as Map)['title'] as String;
        expect(sent, '🇹🇼' * 30);
      }, backend);
    });

    group('search while an IME is composing', () {
      Future<void> type(
        WidgetTester tester,
        String text, {
        required bool composing,
        required Duration wait,
      }) async {
        await tester.showKeyboard(find.byType(TextField).last);
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: composing
                ? TextRange(start: 0, end: text.length)
                : TextRange.empty,
          ),
        );
        await tester.pump(wait);
        await tester.pump();
      }

      List<String> searches() => [
        for (final r in requests) ?r.url.queryParameters['q'],
      ];

      testWidgets('waits for the committed text', (tester) async {
        await http.runWithClient(() async {
          historyItems = [
            {'id': 5, 'title': '東京穿搭'},
          ];
          await pumpAssistant(tester);
          await tapToolbar(tester, 'History');
          const long = Duration(seconds: 3);
          await type(tester, 'ㄉㄨㄥ', composing: true, wait: long);
          await type(tester, '東', composing: true, wait: long);
          expect(searches(), isEmpty);
          expect(find.text('東京穿搭'), findsOneWidget);
          // The same text, now committed.
          await type(
            tester,
            '東',
            composing: false,
            wait: const Duration(milliseconds: 500),
          );
          expect(searches(), ['東']);
        }, backend);
      });

      testWidgets(
        'Latin letters search after a longer pause on Android, '
        'only once committed on iOS',
        (tester) async {
          await http.runWithClient(() async {
            historyItems = [
              {'id': 5, 'title': 'Tokyo trip'},
            ];
            await pumpAssistant(tester);
            await tapToolbar(tester, 'History');
            await type(
              tester,
              'Tokyo',
              composing: true,
              wait: const Duration(milliseconds: 600),
            );
            expect(searches(), isEmpty);
            await tester.pump(const Duration(seconds: 1));
            await tester.pump();
            expect(
              searches(),
              defaultTargetPlatform == TargetPlatform.android
                  ? ['Tokyo']
                  : isEmpty,
            );
          }, backend);
        },
        variant: const TargetPlatformVariant({
          TargetPlatform.android,
          TargetPlatform.iOS,
        }),
      );
    });

    testWidgets('a swipe deletes a conversation after confirming', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops', 'updated_at': null},
        ];
        await pumpAssistant(tester);
        await tapToolbar(tester, 'History');

        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();
        expect(find.text('Delete Conversation?'), findsOneWidget);
        await tester.tap(find.text('Delete').last);
        await tester.pumpAndSettle();

        final delete = requests.where((r) => r.method == 'DELETE').single;
        expect(delete.url.path, endsWith('/assistant/conversations/5'));
        expect(find.text('Black tops'), findsNothing);
        expect(find.text('No conversations yet.'), findsOneWidget);
      }, backend);
    });
  });

  group('layout', () {
    for (final c in layoutCases) {
      testWidgets('history rows stay readable: ${describeCase(c)}', (
        tester,
      ) async {
        await http.runWithClient(() async {
          applyLayoutCase(tester, c);
          const title = '微正式日常穿搭';
          historyItems = [
            {
              'id': 5,
              'title': title,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
            {'id': 6, 'title': 'Winter coats', 'updated_at': '2020-12-25'},
          ];
          fake.conversations.add(const AssistantConversation(id: 5));
          await pumpApp(tester, const AssistantHistoryPage());
          await tester.pumpAndSettle();
          for (final text in [title, 'Winter coats']) {
            expect(isTruncated(tester, find.text(text)), isFalse);
            expectNoBrokenWords(tester, find.text(text));
          }
        }, backend);
      });

      testWidgets('messages, their state lines and the input caption stay '
          'whole: ${describeCase(c)}', (tester) async {
        await http.runWithClient(() async {
          fake.conversations.add(const AssistantConversation(id: 5));
          fake.stored[5] = [
            assistantMessage(
              1,
              AssistantRole.user,
              text: 'What should I wear to a wedding in Taichung tomorrow?',
              createdAt: DateTime(2020, 12, 24, 22, 30),
            ),
            assistantMessage(
              2,
              AssistantRole.model,
              text: 'A light blazer over a knit top works well.',
              status: AssistantMessageStatus.interrupted,
            ),
            assistantMessage(3, AssistantRole.user, text: 'And shoes?'),
            AssistantMessage(
              id: 4,
              role: AssistantRole.model,
              text: '',
              status: AssistantMessageStatus.failed,
              errorCode: 'ASSISTANT_REPLY_FAILED',
              replyToMessageId: 3,
            ),
          ];
          await pumpAssistant(tester);
          applyLayoutCase(tester, c, height: 900);
          await tester.pumpAndSettle();
          final l10n = lookupAppLocalizations(c.locale);
          for (final text in [
            l10n.assistantReplyIncomplete,
            l10n.assistantReplyFailed,
            l10n.pointsCostFree,
          ]) {
            expect(isTruncated(tester, find.text(text)), isFalse);
            expectNoBrokenWords(tester, find.text(text));
          }
          expect(find.text(l10n.retry), findsOneWidget);
          final time = find.textContaining('2020');
          await tester.scrollUntilVisible(
            time,
            -200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(isTruncated(tester, time), isFalse);
          expectNoBrokenWords(tester, time);
          expect(find.byType(Divider), findsNWidgets(2));
        }, backend);
      });
    }
  });

  group('cards', () {
    /// A stored reply carrying [cards].
    void storeReply(List<AssistantCard> cards, {String text = 'Here you go.'}) {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'Show me'),
        AssistantMessage(
          id: 2,
          role: AssistantRole.model,
          text: text,
          status: AssistantMessageStatus.complete,
          cards: cards,
        ),
      ];
    }

    testWidgets('garments show as the closet cards, the closet copy first', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantGarmentsCard([
            AssistantGarment(id: 9, name: 'Card name'),
            AssistantGarment(id: 10, name: 'Not in closet', category: 'Bottom'),
          ]),
        ]);
        await pumpAssistant(
          tester,
          closet: const [
            Garment(
              id: 9,
              name: 'Closet name',
              category: GarmentCategory.top,
              subCategory: 'T-Shirt',
              uploadUrl: '',
              objectName: '',
            ),
          ],
        );
        expect(find.byType(GarmentCard), findsNWidgets(2));
        expect(find.text('Closet name'), findsOneWidget);
        expect(find.text('Card name'), findsNothing);
        expect(find.text('Not in closet'), findsOneWidget);
      }, backend);
    });

    testWidgets('each suggested combination shows right under its own text', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantGarmentsCard([
            AssistantGarment(id: 1, name: 'Polo'),
            AssistantGarment(id: 2, name: 'Chinos'),
          ]),
          AssistantGarmentsCard([
            AssistantGarment(id: 1, name: 'Polo'),
            AssistantGarment(id: 3, name: 'Jeans'),
          ]),
        ], text: 'Two ideas:\n\n第一套是**智能休閒風**，俐落。\n\n第二套是**街頭率性風**，休閒。\n\n');
        await pumpAssistant(tester);
        final first = tester.getRect(find.text('第一套是智能休閒風，俐落。'));
        final second = tester.getRect(find.text('第二套是街頭率性風，休閒。'));
        final chinos = tester.getRect(find.text('Chinos'));
        final jeans = tester.getRect(find.text('Jeans'));
        expect(find.text('Polo'), findsNWidgets(2));
        expect(chinos.top, greaterThan(first.bottom));
        expect(chinos.bottom, lessThan(second.top));
        expect(jeans.top, greaterThan(second.bottom));
      }, backend);
    });

    testWidgets('garments sent one by one that make an outfit offer Create '
        'Outfit once; a button for other garments stays', (tester) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantGarmentsCard([
            AssistantGarment(id: 1, name: 'G1', category: 'Top'),
          ]),
          AssistantGarmentsCard([
            AssistantGarment(id: 2, name: 'G2', category: 'Bottom'),
          ]),
          AssistantNavigateCard(
            screen: AssistantScreen.createOutfit,
            garmentIds: [2, 1],
          ),
          AssistantNavigateCard(
            screen: AssistantScreen.createOutfit,
            garmentIds: [1],
            label: 'Style G1',
          ),
        ]);
        await pumpAssistant(tester);
        expect(
          find.widgetWithText(TextButton, 'Create Outfit'),
          findsOneWidget,
        );
        expect(find.byType(PillButton), findsOneWidget);
        expect(find.text('Style G1'), findsOneWidget);
      }, backend);
    });

    testWidgets(
      'a combination offers Create Outfit with its garments, in place '
      'of the backend\'s button; a plain list doesn\'t',
      (tester) async {
        await http.runWithClient(() async {
          Garment garment(int id, GarmentCategory category) => Garment(
            id: id,
            name: 'G$id',
            category: category,
            subCategory: '',
            uploadUrl: '',
            objectName: '',
          );
          storeReply(const [
            AssistantGarmentsCard([
              AssistantGarment(id: 1, name: 'G1', category: 'Top'),
              AssistantGarment(id: 2, name: 'G2', category: 'Bottom'),
            ]),
            AssistantNavigateCard(
              screen: AssistantScreen.createOutfit,
              garmentIds: [1, 2],
            ),
            AssistantGarmentsCard([
              AssistantGarment(id: 3, name: 'G3', category: 'Outer'),
              AssistantGarment(id: 4, name: 'G4', category: 'Outer'),
            ]),
          ]);
          await pumpAssistant(
            tester,
            closet: [
              garment(1, GarmentCategory.top),
              garment(2, GarmentCategory.bottom),
            ],
          );
          final create = find.widgetWithText(TextButton, 'Create Outfit');
          expect(create, findsOneWidget);
          expect(find.byType(PillButton), findsNothing);
          expect(
            tester.getTopLeft(create).dy,
            greaterThanOrEqualTo(
              tester.getBottomLeft(find.byType(GarmentCard).first).dy,
            ),
          );
          await tester.ensureVisible(create);
          await tester.tap(create);
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final page = tester.widget<CreateOutfitPage>(
            find.byType(CreateOutfitPage),
          );
          expect([for (final g in page.initialGarments) g.id], [1, 2]);
        }, backend);
      },
    );

    testWidgets('outfits sent as separate cards share one row, each once', (
      tester,
    ) async {
      await http.runWithClient(() async {
        const weekend = AssistantOutfit(id: 410, groupId: 253, name: 'Weekend');
        const office = AssistantOutfit(id: 411, groupId: 254, name: 'Office');
        storeReply(const [
          AssistantOutfitsCard([weekend]),
          AssistantOutfitsCard([office, weekend]),
        ]);
        await pumpAssistant(tester);
        expect(find.byType(OutfitCard), findsNWidgets(2));
        final first = tester.getRect(find.byType(OutfitCard).at(0));
        final second = tester.getRect(find.byType(OutfitCard).at(1));
        expect(second.top, first.top);
        expect(second.left, greaterThan(first.right));
      }, backend);
    });

    testWidgets('an outfit no longer saved says so when tapped', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantOutfitsCard([
            AssistantOutfit(id: 410, groupId: 253, name: 'Weekend'),
          ]),
        ]);
        await pumpAssistant(tester);
        expect(find.byType(OutfitCard), findsOneWidget);
        await tester.tap(find.byType(OutfitCard));
        await tester.pumpAndSettle();
        expect(requests.any((r) => r.url.path.endsWith('/outfit/253')), isTrue);
        expect(
          find.text('This outfit is no longer available.'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 5));
      }, backend);
    });

    testWidgets('navigation buttons use the backend label or the App\'s own, '
        'and a day other than today has none', (tester) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantNavigateCard(
            screen: AssistantScreen.points,
            label: 'See your balance',
          ),
          AssistantNavigateCard(screen: AssistantScreen.wardrobeInsights),
          AssistantNavigateCard(
            screen: AssistantScreen.dailyOutfit,
            date: '1999-01-01',
          ),
          AssistantNavigateCard(screen: AssistantScreen.closet),
        ]);
        await pumpAssistant(tester);
        expect(find.text('See your balance'), findsOneWidget);
        expect(find.text('View Wardrobe Insights'), findsOneWidget);
        expect(find.text("View Today's Outfit"), findsNothing);
        expect(find.text('Go to Closet'), findsNothing, reason: 'no shell');

        await tester.tap(find.text('View Wardrobe Insights'));
        await tester.pumpAndSettle();
        expect(find.byType(WardrobeInsightsPage), findsOneWidget);
      }, backend);
    });

    testWidgets('a wardrobe tab closes the assistant and switches the shell', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeReply(const [
          AssistantNavigateCard(screen: AssistantScreen.closet),
        ]);
        final selected = <WardrobeTab>[];
        await pumpAssistant(tester, onSelectTab: selected.add);
        await tester.tap(find.text('Go to Closet'));
        await tester.pumpAndSettle();
        expect(selected, [WardrobeTab.closet]);
        expect(find.byType(AssistantPage), findsNothing);
      }, backend);
    });
  });

  group('proposed actions', () {
    void storeAction(AssistantAction action) {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'Plan Friday'),
        assistantActionMessage(2, action),
      ];
    }

    testWidgets('Confirm runs a free proposal and shows what it produced', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeAction(
          assistantAction(
            30,
            kind: AssistantActionKind.pinDailyOutfit,
            points: 0,
          ),
        );
        fake.onConfirm = (_, id) async => AssistantActionOutcome(
          action: assistantAction(
            id,
            kind: AssistantActionKind.pinDailyOutfit,
            status: AssistantActionStatus.succeeded,
          ),
          cards: const [AssistantNavigateCard(screen: AssistantScreen.points)],
        );
        await pumpAssistant(tester);
        expect(find.text('Try on: white shirt + jeans'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AssistantActionCard),
            matching: find.text('Free'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(AssistantActionCard.cancelKey), findsOneWidget);

        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        expect(fake.confirms.single.actionId, 30);
        expect(find.text('Done'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AssistantActionCard),
            matching: find.text('Free'),
          ),
          findsNothing,
        );
        expect(find.byKey(AssistantActionCard.confirmKey), findsNothing);
        expect(find.text('View Points'), findsOneWidget);
      }, backend);
    });

    testWidgets('a try-on names its price and asks for AI consent before '
        'sending', (tester) async {
      UserAcknowledgement.debugGrantedOverride = null;
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
      await http.runWithClient(() async {
        storeAction(assistantAction(30));
        await pumpAssistant(tester);
        expect(find.text('Uses 20 points'), findsOneWidget);
        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsOneWidget);
        await tester.tap(
          find.text(
            lookupAppLocalizations(const Locale('en')).aiConsentDecline,
          ),
        );
        await tester.pumpAndSettle();
        expect(fake.confirms, isEmpty);
      }, backend);
    });

    testWidgets('a failed run shows its error with Retry and Cancel; Cancel '
        'greys it out', (tester) async {
      await http.runWithClient(() async {
        storeAction(
          assistantAction(
            30,
            kind: AssistantActionKind.updateGarment,
            status: AssistantActionStatus.failed,
          ),
        );
        await pumpAssistant(tester);
        expect(
          find.text("Couldn't complete this. Please try again."),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);

        await tester.tap(find.byKey(AssistantActionCard.cancelKey));
        await tester.pumpAndSettle();
        expect(fake.cancels, [30]);
        expect(find.text('Cancelled'), findsOneWidget);
        expect(find.byKey(AssistantActionCard.confirmKey), findsNothing);
        expect(find.byKey(AssistantActionCard.cancelKey), findsNothing);
      }, backend);
    });

    testWidgets('a refused confirm shows the shared copy on the card', (
      tester,
    ) async {
      await http.runWithClient(() async {
        storeAction(
          assistantAction(30, kind: AssistantActionKind.addToSuitcase),
        );
        fake.onConfirm = (_, _) async =>
            throw assistantApiError(503, 'FEATURE_DISABLED');
        await pumpAssistant(tester);
        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).assistantPaused),
          findsOneWidget,
        );
        expect(find.byKey(AssistantActionCard.confirmKey), findsOneWidget);
      }, backend);
    });
  });

  group('an analysed photo', () {
    const ready = AssistantGarmentDraft(
      id: 70,
      status: AssistantGarmentDraftStatus.ready,
      name: 'Blue Oxford Shirt',
      category: 'Top',
    );

    void storeDraft(AssistantGarmentDraft draft) {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'Add this'),
        assistantActionMessage(
          2,
          assistantAction(
            30,
            kind: AssistantActionKind.analyzeGarmentPhoto,
            status: AssistantActionStatus.succeeded,
          ),
          resultCards: [AssistantGarmentDraftCard(draft)],
        ),
      ];
    }

    testWidgets('its analysis asks for AI consent first', (tester) async {
      UserAcknowledgement.debugGrantedOverride = null;
      SharedPreferences.setMockInitialValues({});
      addTearDown(() => UserAcknowledgement.debugGrantedOverride = true);
      await http.runWithClient(() async {
        fake.conversations.add(const AssistantConversation(id: 5));
        fake.stored[5] = [
          assistantMessage(1, AssistantRole.user, text: 'Add this'),
          assistantActionMessage(
            2,
            assistantAction(30, kind: AssistantActionKind.analyzeGarmentPhoto),
          ),
        ];
        await pumpAssistant(tester);
        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(
            lookupAppLocalizations(const Locale('en')).aiConsentDecline,
          ),
        );
        await tester.pumpAndSettle();
        expect(fake.confirms, isEmpty);
      }, backend);
    });

    testWidgets('a price that changed is not charged: it says so and the card '
        'shows the new one', (tester) async {
      await http.runWithClient(() async {
        fake.conversations.add(const AssistantConversation(id: 5));
        void store(int points) => fake.stored[5] = [
          assistantMessage(1, AssistantRole.user, text: 'Add this'),
          assistantActionMessage(
            2,
            assistantAction(
              30,
              kind: AssistantActionKind.analyzeGarmentPhoto,
              points: points,
            ),
          ),
        ];
        store(0);
        fake.onConfirm = (_, _) async {
          store(2);
          throw assistantApiError(409, 'ASSISTANT_ACTION_COST_CHANGED');
        };
        await pumpAssistant(tester);
        expect(
          find.descendant(
            of: find.byType(AssistantActionCard),
            matching: find.text('Free'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        expect(find.text('Uses 2 points'), findsOneWidget);
        expect(find.textContaining('The price has changed'), findsOneWidget);
        expect(find.byKey(AssistantActionCard.confirmKey), findsOneWidget);
      }, backend);
    });

    testWidgets('Check & Add opens Garment Details with the analysis, and '
        'nothing is added by it', (tester) async {
      await http.runWithClient(
        () async {
          storeDraft(ready);
          fake.onGetDraft = (_) async => const AssistantGarmentDraftDetail(
            draft: AssistantGarmentDraft(
              id: 70,
              status: AssistantGarmentDraftStatus.ready,
              image: AssistantImage(url: 'https://cdn.test/cut.webp'),
            ),
            metadata: {'category': 'Top', 'brand': 'Acme'},
            analysisToken: 'an-1',
          );
          await pumpAssistant(tester);
          expect(find.text('Blue Oxford Shirt'), findsOneWidget);
          expect(find.text('Not in your closet yet'), findsOneWidget);
          final tempDir = Directory.systemTemp.createTempSync('uwearis_draft');
          addTearDown(() => tempDir.deleteSync(recursive: true));
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tempDir.path,
          );
          await tester.runAsync(() => tester.tap(find.text('Check & Add')));
          // Real file writes: how long they take depends on the machine.
          for (var i = 0; i < 200; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            await tester.pump();
            if (find.byType(GarmentDetailsPage).evaluate().isNotEmpty) break;
          }
          await tester.pump(const Duration(milliseconds: 500));
          final page = tester.widget<GarmentDetailsPage>(
            find.byType(GarmentDetailsPage),
          );
          expect(page.assistantDraftId, 70);
          expect(page.analysisToken, 'an-1');
          expect(page.initialAnalysisData, {
            'category': 'Top',
            'brand': 'Acme',
          });
          expect(page.initialGarment.id, isNull);
        },
        () => MockClient((request) async {
          if (request.url.host == 'cdn.test') {
            return http.Response.bytes([1, 2, 3], 200);
          }
          return jsonResponse(envelope(null));
        }),
      );
    });

    testWidgets('one found added meanwhile re-reads the closet', (
      tester,
    ) async {
      var closetReads = 0;
      await http.runWithClient(
        () async {
          storeDraft(ready);
          fake.onGetDraft = (_) async => const AssistantGarmentDraftDetail(
            draft: AssistantGarmentDraft(
              id: 70,
              status: AssistantGarmentDraftStatus.added,
              garmentId: 12,
            ),
          );
          await pumpAssistant(tester, closet: const []);
          ProviderScope.containerOf(
            tester.element(find.byType(AssistantPage)),
          ).read(garmentsProvider);
          await tester.pumpAndSettle();
          closetReads = 0;
          await tester.tap(find.text('Check & Add'));
          await tester.pumpAndSettle();
          expect(find.text('Check & Add'), findsNothing);
          expect(closetReads, 1);
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
        },
        () => MockClient((request) async {
          if (request.url.path.endsWith('/garments')) closetReads++;
          return jsonResponse(envelope({'items': [], 'total': 0}));
        }),
      );
    });

    testWidgets('an expired one says so and offers nothing', (tester) async {
      await http.runWithClient(() async {
        storeDraft(ready);
        fake.onGetDraft = (_) async =>
            throw assistantApiError(410, 'ASSISTANT_GARMENT_DRAFT_EXPIRED');
        await pumpAssistant(tester);
        await tester.tap(find.text('Check & Add'));
        await tester.pumpAndSettle();
        expect(find.byType(GarmentDetailsPage), findsNothing);
        expect(find.text('Check & Add'), findsNothing);
        expect(find.textContaining('has expired'), findsWidgets);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }, backend);
    });

    testWidgets('one already added opens its garment', (tester) async {
      await http.runWithClient(() async {
        storeDraft(
          const AssistantGarmentDraft(
            id: 70,
            status: AssistantGarmentDraftStatus.added,
            garmentId: 1,
          ),
        );
        await pumpAssistant(tester);
        expect(find.text('Added to your closet'), findsOneWidget);
        expect(find.text('Check & Add'), findsNothing);
        expect(find.text('View Item'), findsOneWidget);
      }, backend);
    });

    for (final c in layoutCases) {
      testWidgets('its card: ${describeCase(c)}', (tester) async {
        applyLayoutCase(tester, c);
        await pumpApp(
          tester,
          Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                AssistantGarmentDraftTile(
                  draft: const AssistantGarmentDraft(
                    id: 70,
                    status: AssistantGarmentDraftStatus.ready,
                    name: 'Embroidered Sweatshirt',
                    category: 'Accessory',
                    image: AssistantImage(url: '/tmp/none.png'),
                  ),
                  onReview: () {},
                  onOpenGarment: (_) {},
                ),
              ],
            ),
          ),
        );
        final tile = find.byType(AssistantGarmentDraftTile);
        final name = find.text('Embroidered Sweatshirt');
        expectWithin(tester, name, tile);
        expectNoBrokenWords(tester, name);
        expectWithin(tester, find.byType(PillButton), tile);
      });
    }
  });

  group('canOpenAssistantScreen', () {
    final now = DateTime(2026, 12, 26, 9);

    test("only today's daily outfit opens", () {
      bool open(String date) => canOpenAssistantScreen(
        AssistantNavigateCard(screen: AssistantScreen.dailyOutfit, date: date),
        canSelectTab: true,
        now: now,
      );
      expect(open('2026-12-26'), isTrue);
      expect(open('2026-12-27'), isFalse);
    });

    test('a wardrobe tab needs the shell', () {
      for (final screen in [
        AssistantScreen.closet,
        AssistantScreen.outfits,
        AssistantScreen.trips,
      ]) {
        final card = AssistantNavigateCard(screen: screen);
        expect(canOpenAssistantScreen(card, canSelectTab: false), isFalse);
        expect(canOpenAssistantScreen(card, canSelectTab: true), isTrue);
      }
      expect(
        canOpenAssistantScreen(
          const AssistantNavigateCard(screen: AssistantScreen.points),
          canSelectTab: false,
        ),
        isTrue,
      );
    });
  });

  group('attachments', () {
    late FakeImagePicker picker;

    setUp(() {
      final original = ImagePickerPlatform.instance;
      picker = FakeImagePicker()..next = '/tmp/picked.jpg';
      ImagePickerPlatform.instance = picker;
      addTearDown(() => ImagePickerPlatform.instance = original);
    });

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Add to message'));
      await tester.pumpAndSettle();
    }

    Future<void> addPhoto(WidgetTester tester) async {
      await openMenu(tester);
      await tester.tap(find.text('Photos'));
      await tester.pumpAndSettle();
    }

    Finder removeButtons() => find.descendant(
      of: find.byType(AssistantAttachmentStrip),
      matching: find.byIcon(Icons.close),
    );

    String typed(WidgetTester tester) =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    testWidgets('"+" offers the four sources, on a blank chat and in a '
        'conversation alike', (tester) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester);
        await openMenu(tester);
        for (final label in ['Camera', 'Photos', 'Closet', 'Outfits']) {
          expect(find.text(label), findsOneWidget);
        }
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        expect(find.text('Camera'), findsNothing);
        expect(find.byType(AssistantAttachmentStrip), findsNothing);

        fake.onSend = (_, _) => Stream.fromIterable(const [
          _reply,
          AssistantTextDelta('Hi.'),
          AssistantMessageEnd(
            messageId: 11,
            status: AssistantMessageStatus.complete,
          ),
        ]);
        await send(tester, 'Hello');
        await tester.pumpAndSettle();
        await openMenu(tester);
        expect(find.text('Camera'), findsOneWidget);
      }, backend);
    });

    testWidgets('a photo without any text goes with a default question', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester);
        await addPhoto(tester);
        await tester.pump(lateTapGuard);
        await tester.tap(find.byTooltip('Send'));
        await tester.pumpAndSettle();
        expect(fake.uploads, [picker.next]);
        expect(fake.sends.single.text, 'Can you take a look at this?');
        expect(
          fake.sentAttachments.single.single,
          isA<AssistantPhotoAttachment>(),
        );
        expect(find.text('Can you take a look at this?'), findsOneWidget);
        expect(removeButtons(), findsNothing);
      }, backend);
    });

    testWidgets('photos are added one after another, keep the typed text, and '
        'only the tapped one is removed', (tester) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester);
        await tester.enterText(find.byType(TextField), 'Match this');
        await addPhoto(tester);
        picker.next = '/tmp/second.jpg';
        await addPhoto(tester);
        expect(removeButtons(), findsNWidgets(2));
        expect(typed(tester), 'Match this');

        await tester.tap(removeButtons().first);
        await tester.pumpAndSettle();
        final left = tester
            .widget<AssistantAttachmentStrip>(
              find.byType(AssistantAttachmentStrip),
            )
            .attachments;
        expect((left.single as AssistantPhotoAttachment).path, picker.next);
        expect(typed(tester), 'Match this');
      }, backend);
    });

    testWidgets('a cancelled album adds nothing', (tester) async {
      await http.runWithClient(() async {
        picker.next = null;
        await pumpAssistant(tester);
        await addPhoto(tester);
        expect(picker.picks, 1);
        expect(find.byType(AssistantAttachmentStrip), findsNothing);
      }, backend);
    });

    testWidgets('a photo is uploaded only when its message is sent, and the '
        'sent one opens full screen', (tester) async {
      await http.runWithClient(() async {
        fake.onSend = (_, _) => Stream.fromIterable(const [
          _reply,
          AssistantTextDelta('Nice.'),
          AssistantMessageEnd(
            messageId: 11,
            status: AssistantMessageStatus.complete,
          ),
        ]);
        await pumpAssistant(tester);
        await addPhoto(tester);
        expect(fake.uploads, isEmpty);
        await send(tester, 'Does this suit me?');
        await tester.pumpAndSettle();
        expect(fake.uploads, ['/tmp/picked.jpg']);
        expect(fake.sentAttachments.single.single.toJson(), {
          'type': 'image',
          'id': 1,
        });
        expect(find.byType(AssistantAttachmentStrip), findsNothing);

        await tester.tap(find.byType(AssistantAttachmentThumbnail));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsOneWidget);
      }, backend);
    });

    testWidgets('a photo the backend refuses offers Edit message, not Retry', (
      tester,
    ) async {
      await http.runWithClient(() async {
        fake.onUpload = (_, _) async =>
            throw assistantApiError(422, 'ASSISTANT_IMAGE_INVALID');
        await pumpAssistant(tester);
        await addPhoto(tester);
        await send(tester, 'Does this suit me?');
        await tester.pumpAndSettle();
        expect(find.textContaining("One of the photos can't"), findsOneWidget);
        expect(find.text('Retry'), findsNothing);
        await tester.tap(find.text('Edit message'));
        await tester.pumpAndSettle();
        expect(typed(tester), 'Does this suit me?');
        expect(removeButtons(), findsOneWidget);
      }, backend);
    });

    testWidgets('no more than six', (tester) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester);
        for (var i = 0; i < 6; i++) {
          await addPhoto(tester);
        }
        await openMenu(tester);
        expect(find.text('Camera'), findsNothing);
        expect(find.text('You can add up to 6 attachments.'), findsOneWidget);
        expect(picker.picks, 6);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
      }, backend);
    });

    Garment garment(int id, String name) => Garment(
      id: id,
      garmentId: id,
      name: name,
      category: GarmentCategory.top,
      subCategory: '',
      uploadUrl: '',
      objectName: '',
    );
    final closet = [garment(1, 'Tee'), garment(2, 'Knit')];
    final office = Outfit.fromJson({
      'outfit_id': 9,
      'group_id': 90,
      'group_type': 'general',
      'status': 'completed',
      'garment_ids': [1, 2],
      'result_image_url': '',
      'season': <String>[],
      'style': <String>[],
    });

    Future<void> pick(
      WidgetTester tester,
      String source,
      List<Finder> cards,
    ) async {
      await openMenu(tester);
      await tester.tap(find.text(source).last);
      await tester.pumpAndSettle();
      for (final card in cards) {
        await tester.tap(card);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.textContaining('Done ('));
      await tester.pumpAndSettle();
    }

    testWidgets('garments and outfits come back from their pickers, go out '
        'with the text and stay on the sent message', (tester) async {
      await http.runWithClient(() async {
        fake.onSend = (_, _) => Stream.fromIterable(const [_reply]);
        await pumpAssistant(tester, closet: closet, outfits: [office]);
        await tester.enterText(find.byType(TextField), 'Compare these');
        await pick(tester, 'Closet', [
          find.byType(GarmentCard).at(0),
          find.byType(GarmentCard).at(1),
        ]);
        await pick(tester, 'Outfits', [find.byType(OutfitCard)]);
        expect(removeButtons(), findsNWidgets(3));
        expect(typed(tester), 'Compare these');

        await tester.pump(lateTapGuard);
        await tester.tap(find.byTooltip('Send'));
        await tester.pump();
        await tester.pump();
        expect(fake.sends.single.text, 'Compare these');
        expect(fake.sentAttachments.single.map((a) => a.toJson()), [
          {'type': 'garment', 'id': 1},
          {'type': 'garment', 'id': 2},
          {'type': 'outfit', 'id': 9},
        ]);
        expect(typed(tester), isEmpty);
        expect(find.byType(AssistantAttachmentStrip), findsNothing);
        expect(find.byType(AssistantAttachmentThumbnail), findsNWidgets(3));
      }, backend);
    });

    testWidgets('the closet picker opens on what is attached, and unchecking '
        'it there removes it', (tester) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester, closet: closet);
        await pick(tester, 'Closet', [find.byType(GarmentCard).at(0)]);
        await addPhoto(tester);
        await pick(tester, 'Closet', [
          find.byType(GarmentCard).at(0),
          find.byType(GarmentCard).at(1),
        ]);
        final left = tester
            .widget<AssistantAttachmentStrip>(
              find.byType(AssistantAttachmentStrip),
            )
            .attachments;
        expect(left.first, isA<AssistantPhotoAttachment>());
        expect((left.last as AssistantGarmentAttachment).garment.id, 2);
        expect(left, hasLength(2));
      }, backend);
    });

    testWidgets('a stored message shows its attachments; a deleted one says '
        'so and opens nothing', (tester) async {
      await http.runWithClient(() async {
        fake.conversations.add(const AssistantConversation(id: 5));
        fake.stored[5] = [
          assistantMessage(
            1,
            AssistantRole.user,
            text: 'Compare these',
            attachments: const [
              AssistantGarmentAttachment(AssistantGarment(id: 1, name: 'Tee')),
              AssistantDeletedAttachment(),
            ],
          ),
          assistantMessage(2, AssistantRole.model, text: 'Sure.'),
        ];
        await pumpAssistant(tester, closet: closet);
        await tester.pumpAndSettle();
        final thumbnails = find.byType(AssistantAttachmentThumbnail);
        expect(thumbnails, findsNWidgets(2));
        expect(
          tester.getBottomLeft(thumbnails.first).dy,
          lessThan(tester.getTopLeft(find.text('Compare these')).dy),
        );
        await tester.tap(find.text('Deleted'));
        await tester.pumpAndSettle();
        expect(find.byType(GarmentDetailsPage), findsNothing);
        // The closet's copy, once something has loaded the closet.
        ProviderScope.containerOf(
          tester.element(find.byType(AssistantPage)),
        ).read(garmentsProvider);
        await tester.pump();
        await tester.tap(thumbnails.first);
        await tester.pumpAndSettle();
        expect(find.byType(GarmentDetailsPage), findsOneWidget);
      }, backend);
    });

    testWidgets('a message refused for a deleted attachment marks it, and Edit '
        'puts the text and the rest back in the field', (tester) async {
      await http.runWithClient(() async {
        fake.onSend = (_, _) => Stream.error(
          const ApiException(
            statusCode: 422,
            errorCode: 'ASSISTANT_ATTACHMENT_UNAVAILABLE',
            message: 'x',
            params: {
              'attachments': [
                {'type': 'garment', 'id': 1},
              ],
            },
          ),
        );
        await pumpAssistant(tester, closet: closet);
        await pick(tester, 'Closet', [
          find.byType(GarmentCard).at(0),
          find.byType(GarmentCard).at(1),
        ]);
        requests.clear();
        await send(tester, 'Style this');
        await tester.pumpAndSettle();
        expect(
          find.text(
            "Something you attached no longer exists, so this wasn't sent.",
          ),
          findsOneWidget,
        );
        expect(find.text('Deleted'), findsOneWidget);
        expect(find.text('Retry'), findsNothing);
        // The closet is read again, so the picker stops offering it.
        expect(
          requests.where((r) => r.url.path.contains('/garments')),
          isNotEmpty,
        );

        // A draft is never written over.
        await tester.enterText(find.byType(TextField), 'Another one');
        await tester.tap(find.text('Edit message'));
        await tester.pump();
        expect(typed(tester), 'Another one');
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), '');
        await tester.tap(find.text('Edit message'));
        await tester.pumpAndSettle();
        expect(typed(tester), 'Style this');
        final left = tester
            .widget<AssistantAttachmentStrip>(
              find.byType(AssistantAttachmentStrip),
            )
            .attachments;
        expect((left.single as AssistantGarmentAttachment).garment.id, 2);
        expect(find.text('Edit message'), findsNothing);
      }, backend);
    });

    testWidgets('a sent outfit moved to another outfit since still opens', (
      tester,
    ) async {
      await http.runWithClient(() async {
        fake.conversations.add(const AssistantConversation(id: 5));
        fake.stored[5] = [
          assistantMessage(
            1,
            AssistantRole.user,
            attachments: const [
              AssistantOutfitAttachment(AssistantOutfit(id: 9, groupId: 70)),
            ],
          ),
        ];
        await pumpAssistant(tester, closet: closet, outfits: [office]);
        ProviderScope.containerOf(
          tester.element(find.byType(AssistantPage)),
        ).read(outfitsProvider);
        await tester.pump();
        await tester.tap(find.byType(AssistantAttachmentThumbnail));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(OutfitDetailsPage), findsOneWidget);
      }, backend);
    });
  });

  group('voice input', () {
    late FakeSpeech speech;

    setUp(() {
      speech = FakeSpeech();
      VoiceDictation.speech = () => speech;
      addTearDown(() => VoiceDictation.speech = SpeechToText.new);
    });

    testWidgets('spoken words are typed, and sending ends the listening', (
      tester,
    ) async {
      await http.runWithClient(() async {
        await pumpAssistant(tester);
        await tester.tap(find.byTooltip('Voice input'));
        await tester.pump();
        await tester.pump();
        expect(find.byTooltip('Stop voice input'), findsOneWidget);
        speech.say('What should I wear');
        await tester.pumpAndSettle();
        expect(find.text('What should I wear'), findsOneWidget);
        expect(fake.sends, isEmpty);

        await tester.pump(lateTapGuard);
        await tester.tap(find.byTooltip('Send'));
        await tester.pump();
        await tester.pump();
        expect(fake.sends.single.text, 'What should I wear');
        expect(speech.cancels, 1);
        speech.say('What should I wear today', isFinal: true);
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        expect(find.byTooltip('Voice input'), findsOneWidget);
      }, backend);
    });

    testWidgets('without permission it points to Settings', (tester) async {
      await http.runWithClient(() async {
        speech.allowed = false;
        await pumpAssistant(tester);
        await tester.tap(find.byTooltip('Voice input'));
        await tester.pumpAndSettle();
        expect(find.text('Allow Voice Input'), findsOneWidget);
        expect(find.text('Open Settings'), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Voice input'), findsOneWidget);
      }, backend);
    });
  });

  testWidgets('a conversation that fails to open still offers History and New '
      'chat', (tester) async {
    await http.runWithClient(() async {
      await pumpAssistant(tester);
      fake.onGetMessages = () => throw assistantApiError(500, 'X');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AssistantPage)),
      );
      await container.read(assistantChatProvider.notifier).openConversation(5);
      await tester.pump();
      expect(find.byTooltip('History'), findsOneWidget);
      await tapToolbar(tester, 'New chat');
      expect(container.read(assistantChatProvider).conversationId, isNull);
      expect(find.byTooltip('New chat'), findsNothing);
      expect(find.byTooltip('History'), findsOneWidget);
    }, backend);
  });
}
