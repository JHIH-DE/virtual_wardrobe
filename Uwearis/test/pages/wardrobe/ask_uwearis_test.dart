import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/agent_status_provider.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/widgets/agent/assistant_action_card.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_strip.dart';
import 'package:uwearis/features/widgets/garment/garment_card.dart';
import 'package:uwearis/features/widgets/outfit/outfit_card.dart';

import '../../helpers/assistant_fakes.dart';
import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/widget_harness.dart';

Garment _garment(int id) => Garment(
  id: id,
  name: 'Garment $id',
  category: GarmentCategory.top,
  subCategory: 'T-Shirt',
  uploadUrl: '',
  objectName: '',
);

Outfit _outfit({OutfitGroupType type = OutfitGroupType.general}) => Outfit(
  id: 9,
  groupId: 70,
  name: 'Office',
  imageUrl: 'https://img.example/9.png',
  groupType: type,
);

/// Garments [ids] and the outfit above, as an assistant reply.
List<AssistantCard> _cards(List<int> ids) => [
  AssistantGarmentsCard([
    for (final id in ids) AssistantGarment(id: id, name: 'Garment $id'),
  ]),
  const AssistantOutfitsCard([
    AssistantOutfit(id: 9, groupId: 70, name: 'Office'),
  ]),
];

void main() {
  late FakeAssistantService fake;

  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
    fake = FakeAssistantService();
    AssistantChatNotifier.service = () => fake;
    AssistantChatNotifier.readDeviceContext = () async =>
        (timezone: null, latitude: null, longitude: null);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  /// [page], over a conversation whose last reply shows garments [ids].
  Future<void> pumpPage(
    WidgetTester tester,
    Widget page, {
    List<int> ids = const [1, 2],
  }) async {
    fake.conversations.add(const AssistantConversation(id: 5));
    fake.stored[5] = [
      assistantMessage(1, AssistantRole.user, text: 'Show me tops'),
      AssistantMessage(
        id: 2,
        role: AssistantRole.model,
        text: 'Here you go.',
        status: AssistantMessageStatus.complete,
        cards: _cards(ids),
      ),
    ];
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      page,
      overrides: [
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier([for (final id in ids) _garment(id)]),
        ),
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier([_outfit()])),
      ],
    );
    await settle(tester);
  }

  Future<void> run(Future<void> Function() body) => http.runWithClient(
    body,
    () => MockClient(
      (_) async =>
          jsonResponse({'error_code': 'X', 'message': 'x'}, status: 404),
    ),
  );

  List<Map<String, Object>?> attached(WidgetTester tester) {
    final strip = find.byType(AssistantAttachmentStrip);
    if (strip.evaluate().isEmpty) return const [];
    return [
      for (final a
          in tester.widget<AssistantAttachmentStrip>(strip).attachments)
        a.toJson(),
    ];
  }

  Future<void> choose(WidgetTester tester, Finder card, String action) async {
    await tester.longPress(card);
    await settle(tester);
    await tester.tap(find.text(action));
    await settle(tester);
  }

  Future<void> askFromMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_vert));
    await settle(tester);
    await tester.tap(find.text('Ask Uwearis'));
    await settle(tester);
  }

  testWidgets('a long press adds a card to the message being written, once, '
      'and sends nothing', (tester) async {
    await run(() async {
      await pumpPage(tester, const AssistantPage());
      await tester.enterText(find.byType(TextField), 'What goes with');

      await choose(tester, find.byType(GarmentCard).first, 'Add to message');
      await choose(tester, find.byType(OutfitCard), 'Add to message');
      final both = [
        {'type': 'garment', 'id': 1},
        {'type': 'outfit', 'id': 9},
      ];
      expect(attached(tester), both);
      expect(find.text('What goes with'), findsOneWidget);

      await choose(tester, find.byType(GarmentCard).first, 'Add to message');
      expect(find.text('Already added to your message.'), findsOneWidget);
      expect(attached(tester), both);
      expect(fake.sends, isEmpty);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('a paused assistant offers no long press', (tester) async {
    await run(() async {
      await pumpPage(tester, const AssistantPage());
      fake.onSend = (_, _) =>
          Stream.error(assistantApiError(503, 'FEATURE_DISABLED'));
      await tester.enterText(find.byType(TextField), 'hello');
      await settle(tester);
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(find.textContaining('paused right now'), findsOneWidget);
      await tester.longPress(find.byType(GarmentCard).first);
      await settle(tester);
      expect(find.text('Add to message'), findsNothing);
    });
  });

  testWidgets('a seventh attachment is refused', (tester) async {
    await run(() async {
      await pumpPage(
        tester,
        const AssistantPage(),
        ids: const [1, 2, 3, 4, 5, 6],
      );
      for (var i = 0; i < 6; i++) {
        await choose(tester, find.byType(GarmentCard).at(i), 'Add to message');
      }
      await choose(tester, find.byType(OutfitCard), 'Add to message');
      expect(find.text('You can add up to 6 attachments.'), findsOneWidget);
      expect(attached(tester), hasLength(6));
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('View details, then Ask Uwearis there, comes back to the same '
      'message', (tester) async {
    await run(() async {
      await pumpPage(tester, const AssistantPage());
      await tester.enterText(find.byType(TextField), 'My draft');

      await choose(tester, find.byType(GarmentCard).first, 'View details');
      expect(find.byType(GarmentDetailsPage), findsOneWidget);
      expect(attached(tester), isEmpty);
      await askFromMenu(tester);
      expect(find.byType(GarmentDetailsPage), findsNothing);

      await tester.tap(find.byType(OutfitCard));
      await settle(tester);
      expect(find.byType(OutfitDetailsPage), findsOneWidget);
      await askFromMenu(tester);
      expect(find.byType(OutfitDetailsPage), findsNothing);

      expect(find.byType(AssistantPage, skipOffstage: false), findsOneWidget);
      expect(find.text('My draft'), findsOneWidget);
      expect(attached(tester), [
        {'type': 'garment', 'id': 1},
        {'type': 'outfit', 'id': 9},
      ]);
      expect(fake.sends, isEmpty);
    });
  });

  testWidgets('Ask Uwearis elsewhere opens the open conversation with the '
      'item attached, over the page', (tester) async {
    await run(() async {
      await pumpPage(tester, GarmentDetailsPage(initialGarment: _garment(1)));
      await askFromMenu(tester);
      expect(find.byType(AssistantPage), findsOneWidget);
      expect(find.text('Here you go.'), findsOneWidget);
      expect(attached(tester), [
        {'type': 'garment', 'id': 1},
      ]);
      expect(fake.sends, isEmpty);

      await tester.pageBack();
      await settle(tester);
      expect(find.byType(GarmentDetailsPage), findsOneWidget);
    });
  });

  /// Confirms the reply's proposal, which succeeds with [result].
  Future<void> confirmProposal(
    WidgetTester tester,
    AssistantActionKind kind,
    Map<String, dynamic> result,
  ) async {
    fake.onSend = (_, _) => Stream.fromIterable([
      assistantStart,
      AssistantCardEvent(
        AssistantPendingActionCard(
          action: assistantAction(30, kind: kind, points: 0),
        ),
      ),
      assistantEnd,
    ]);
    fake.onConfirm = (_, id) async => AssistantActionOutcome(
      action: assistantAction(
        id,
        kind: kind,
        status: AssistantActionStatus.succeeded,
        result: result,
      ),
    );
    await tester.enterText(find.byType(TextField).hitTestable(), 'Do it');
    await settle(tester);
    await tester.tap(find.byTooltip('Send'));
    await settle(tester);
    await tester.tap(find.byKey(AssistantActionCard.confirmKey));
    await settle(tester);
  }

  testWidgets('a garment the assistant renamed keeps its new name through '
      'the next edit in Garment Details', (tester) async {
    final patches = <Map<String, dynamic>>[];
    await http.runWithClient(
      () async {
        await pumpPage(tester, GarmentDetailsPage(initialGarment: _garment(1)));
        await askFromMenu(tester);
        await confirmProposal(tester, AssistantActionKind.updateGarment, {
          'garment_id': 1,
          'name': 'Linen shirt',
          'is_hidden': true,
        });
        await tester.pageBack();
        await settle(tester);
        expect(find.text('Linen shirt'), findsOneWidget);
        expect(find.byIcon(Icons.visibility_off), findsOneWidget);
        expect(patches, isEmpty);

        await tester.enterText(find.byType(TextField).first, 'Acme');
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        expect(patches.last['name'], 'Linen shirt');
      },
      () => MockClient((request) async {
        if (request.method == 'PATCH' &&
            request.url.path.endsWith('/garments/1')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          patches.add(body);
          return jsonResponse(
            envelope({
              'id': 1,
              'name': body['name'],
              'category': 'Top',
              'sub_category': 'T-Shirt',
            }),
          );
        }
        return jsonResponse({'error_code': 'X', 'message': 'x'}, status: 404);
      }),
    );
  });

  testWidgets('a day the assistant planned shows on Outfit Details '
      'underneath', (tester) async {
    await run(() async {
      final day = DateTime.now().add(const Duration(days: 1));
      final page = OutfitDetailsPage(
        outfit: _outfit().copyWith(pinnedDates: const []),
      );
      await pumpPage(tester, page);
      expect(find.textContaining('Planned'), findsNothing);
      await askFromMenu(tester);
      await confirmProposal(tester, AssistantActionKind.pinDailyOutfit, {
        'date': dailyOutfitDateKey(day),
        'outfit_id': 9,
      });
      await tester.pageBack();
      await settle(tester);
      expect(find.textContaining('Planned'), findsOneWidget);
    });
  });

  group('Ask Uwearis waits for a delete in progress:', () {
    for (final (name, page, action) in [
      (
        'garment',
        GarmentDetailsPage(initialGarment: _garment(1)),
        'Delete Garment',
      ),
      ('outfit', OutfitDetailsPage(outfit: _outfit()), 'Delete Outfit'),
    ]) {
      testWidgets(name, (tester) async {
        final reply = Completer<http.Response>();
        await http.runWithClient(
          () async {
            await pumpPage(tester, page);
            await tester.tap(find.byIcon(Icons.more_vert));
            await settle(tester);
            await tester.tap(find.text(action));
            await settle(tester);
            await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
            await settle(tester);
            await askFromMenu(tester);
            expect(find.byType(AssistantPage), findsNothing);
            reply.complete(
              jsonResponse({'error_code': 'X', 'message': 'x'}, status: 500),
            );
            await settle(tester);
          },
          () => MockClient(
            (request) async => request.method == 'DELETE'
                ? reply.future
                : jsonResponse({
                    'error_code': 'X',
                    'message': 'x',
                  }, status: 404),
          ),
        );
      });
    }
  });

  testWidgets('closing an assistant opened over another leaves the first '
      'one on screen', (tester) async {
    await run(() async {
      await pumpPage(tester, const AssistantPage());
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AssistantPage)),
      );
      Navigator.of(
        tester.element(find.byType(AssistantPage)),
      ).push(MaterialPageRoute<void>(builder: (_) => const AssistantPage()));
      await settle(tester);
      await tester.pageBack();
      await settle(tester);

      // News that arrives in view doesn't mark the nav bar.
      fake.onSend = (_, _) => Stream.fromIterable([
        assistantStart,
        AssistantCardEvent(
          AssistantPendingActionCard(action: assistantAction(1)),
        ),
        assistantEnd,
      ]);
      await tester.enterText(find.byType(TextField), 'Try it on');
      await settle(tester);
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(container.read(agentStatusProvider), AgentStatus.idle);
    });
  });

  group('Outfit Details offers it', () {
    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await settle(tester);
    }

    testWidgets('for a saved outfit', (tester) async {
      await run(() async {
        await pumpPage(tester, OutfitDetailsPage(outfit: _outfit()));
        await askFromMenu(tester);
        expect(attached(tester), [
          {'type': 'outfit', 'id': 9},
        ]);
      });
    });

    testWidgets('not for one still unsaved, or outside general outfits', (
      tester,
    ) async {
      await run(() async {
        await pumpPage(
          tester,
          OutfitDetailsPage(outfit: _outfit(), isNew: true),
        );
        await openMenu(tester);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Ask Uwearis'), findsNothing);
      });
      await tester.pumpWidget(const SizedBox());
      final other = OutfitGroupType.values.firstWhere(
        (t) => t != OutfitGroupType.general,
      );
      await run(() async {
        await pumpPage(tester, OutfitDetailsPage(outfit: _outfit(type: other)));
        await openMenu(tester);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Ask Uwearis'), findsNothing);
      });
    });
  });
}
