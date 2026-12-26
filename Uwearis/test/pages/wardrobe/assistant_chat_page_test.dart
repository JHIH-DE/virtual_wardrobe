import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/utils/user_acknowledgement.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_history_page.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_navigation.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_action_card.dart';
import 'package:uwearis/features/widgets/common/wardrobe_nav_bar.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';
import 'package:uwearis/features/widgets/outfit/outfit_card.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';

import '../../helpers/assistant_fakes.dart';
import '../../helpers/fake_auth.dart';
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
      return jsonResponse(
        envelope({
          'items': historyItems,
          'total': historyItems.length,
          'page': 1,
          'size': 20,
        }),
      );
    }
    if (request.method == 'DELETE') return jsonResponse(envelope(null));
    return jsonResponse({'error_code': 'X', 'message': 'x'}, status: 404);
  });

  Future<void> pumpAssistant(
    WidgetTester tester, {
    List<Garment> closet = const [],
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
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier(const [])),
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

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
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
      expect(find.byTooltip('Conversations'), findsOneWidget);
      expect(find.byTooltip('New conversation'), findsOneWidget);
      expect(find.text('10 free messages left today'), findsOneWidget);

      await tester.tap(find.byTooltip('New conversation'));
      await tester.pump();
      expect(find.text('Add a garment'), findsOneWidget);
      expect(find.byTooltip('New conversation'), findsNothing);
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
      expect(find.text('9 free messages left today'), findsOneWidget);

      events.add(const AssistantTextDelta('You have 3.'));
      await tester.pump();
      expect(find.text('You have 3.'), findsOneWidget);
      expect(find.text('Checking your closet…'), findsNothing);

      await tester.tap(find.byTooltip('Stop'));
      await tester.pumpAndSettle();
      expect(cancelled, isTrue);
      expect(find.byTooltip('Stop'), findsNothing);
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

  testWidgets('a paused assistant says so and the field is disabled', (
    tester,
  ) async {
    await http.runWithClient(() async {
      fake.onCreate = () async =>
          throw assistantApiError(503, 'FEATURE_DISABLED');
      await pumpAssistant(tester);
      await send(tester, 'hello');
      expect(
        find.text(
          'The assistant is paused right now. You can still read your '
          'conversations.',
        ),
        findsWidgets,
      );
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(find.text('Retry'), findsNothing);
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
        await tester.tap(find.byTooltip('Conversations'));
        await tester.pumpAndSettle();
        expect(find.byType(AssistantHistoryPage), findsOneWidget);
        expect(find.text('Black tops'), findsOneWidget);
        expect(find.text('New conversation'), findsOneWidget);

        await tester.tap(find.text('Black tops'));
        await tester.pumpAndSettle();
        expect(find.byType(AssistantHistoryPage), findsNothing);
        expect(find.text('Black tops?'), findsOneWidget);
      }, backend);
    });

    testWidgets('a swipe deletes a conversation after confirming', (
      tester,
    ) async {
      await http.runWithClient(() async {
        historyItems = [
          {'id': 5, 'title': 'Black tops', 'updated_at': null},
        ];
        await pumpAssistant(tester);
        await tester.tap(find.byTooltip('Conversations'));
        await tester.pumpAndSettle();

        await tester.drag(find.text('Black tops'), const Offset(-300, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(LucideIcons400.trash2));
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
      testWidgets('messages, their state lines and the input caption stay '
          'whole: ${describeCase(c)}', (tester) async {
        await http.runWithClient(() async {
          fake.conversations.add(const AssistantConversation(id: 5));
          fake.stored[5] = [
            assistantMessage(
              1,
              AssistantRole.user,
              text: 'What should I wear to a wedding in Taichung tomorrow?',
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
            l10n.assistantFreeMessagesLeft(10),
          ]) {
            expect(isTruncated(tester, find.text(text)), isFalse);
            expectNoBrokenWords(tester, find.text(text));
          }
          expect(find.text(l10n.retry), findsOneWidget);
        }, backend);
      });
    }
  });

  group('cards', () {
    /// A stored reply carrying [cards].
    void storeReply(List<AssistantCard> cards) {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user, text: 'Show me'),
        AssistantMessage(
          id: 2,
          role: AssistantRole.model,
          text: 'Here you go.',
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
        expect(find.text('Free'), findsOneWidget);
        expect(find.byKey(AssistantActionCard.cancelKey), findsOneWidget);

        await tester.tap(find.byKey(AssistantActionCard.confirmKey));
        await tester.pumpAndSettle();
        expect(fake.confirms.single.actionId, 30);
        expect(find.text('Done'), findsOneWidget);
        expect(find.text('Free'), findsNothing);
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
}
