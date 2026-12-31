import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/data/assistant.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_sheet.dart';
import 'package:uwearis/features/widgets/agent/assistant_attachment_strip.dart';
import 'package:uwearis/features/widgets/agent/assistant_input_bar.dart';
import 'package:uwearis/features/widgets/common/app_divider.dart';
import 'package:uwearis/features/widgets/garment/garment_collage.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../helpers/fake_auth.dart';
import '../helpers/seeded_notifiers.dart';
import '../helpers/text_scale_harness.dart';
import '../helpers/widget_harness.dart';

const _mixed = <AssistantAttachment>[
  AssistantPhotoAttachment('/tmp/a.jpg'),
  AssistantGarmentAttachment(AssistantGarment(id: 1, name: 'White Shirt')),
  AssistantOutfitAttachment(
    AssistantOutfit(id: 2, groupId: 3, name: 'Office', garmentIds: [1]),
  ),
  AssistantPhotoAttachment('/tmp/b.jpg'),
  AssistantPhotoAttachment('/tmp/c.jpg'),
];

final _shirt = Garment(
  id: 1,
  name: 'White Shirt',
  category: GarmentCategory.top,
  subCategory: '',
  uploadUrl: '',
  objectName: '',
  imageUrl: '',
);

void main() {
  setUpAll(loadAppFont);
  setUp(setUpFakeAuth);

  Future<TextEditingController> pumpBar(
    WidgetTester tester, {
    List<AssistantAttachment> attachments = _mixed,
    ValueChanged<AssistantAttachment>? onRemove,
    VoidCallback? onAdd,
    bool enabled = true,
    VoidCallback? onSend,
    bool listening = false,
    bool replying = false,
    String text = '',
  }) async {
    final controller = TextEditingController(text: text);
    addTearDown(controller.dispose);
    await pumpApp(
      tester,
      Scaffold(
        appBar: AppBar(),
        body: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              const Expanded(child: SizedBox()),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight),
                child: AssistantInputBar(
                  controller: controller,
                  attachments: attachments,
                  onRemoveAttachment: onRemove,
                  onAddAttachment: onAdd ?? () {},
                  onVoice: () {},
                  listening: listening,
                  replying: replying,
                  onSend: onSend ?? () {},
                  onStop: () {},
                  enabled: enabled,
                  price: (
                    label: 'Free',
                    description: '10 free messages left',
                    free: true,
                  ),
                  maxLength: 2000,
                ),
              ),
            ],
          ),
        ),
      ),
      overrides: [
        garmentsProvider.overrideWith(() => SeededGarmentsNotifier([_shirt])),
      ],
    );
    await tester.pump();
    return controller;
  }

  for (final c in layoutCases) {
    testWidgets('attachments above a long text, keyboard up: '
        '${describeCase(c)}', (tester) async {
      // The narrow case is also the shortest phone.
      final small = c.width == 320;
      applyLayoutCase(tester, c, height: small ? 568 : 844);
      tester.view.viewInsets = FakeViewPadding(bottom: (small ? 253 : 336) * 3);
      await pumpBar(tester, text: 'Which of these go together? ' * 12);
      expect(tester.takeException(), isNull);

      final bar = find.byType(AssistantInputBar);
      expectWithin(tester, find.byType(AssistantAttachmentStrip), bar);
      expectWithin(tester, find.byType(TextField), bar);
      final l10n = AppLocalizations.of(tester.element(bar));
      for (final tooltip in [l10n.assistantAddToMessage, l10n.assistantSend]) {
        expect(tester.getSize(find.byTooltip(tooltip)).height, 44);
      }
    });

    testWidgets('the "+" menu: ${describeCase(c)}', (tester) async {
      applyLayoutCase(tester, c, height: 667);
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showAssistantAttachmentSheet(context, photos: true),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final l10n = AppLocalizations.of(tester.element(find.text('open')));
      for (final label in [
        l10n.takePhotoLabel,
        l10n.assistantAttachPhotos,
        l10n.navCloset,
        l10n.navOutfits,
      ]) {
        expectWithin(tester, find.text(label), find.byType(BottomSheet));
      }
      // Under the title only.
      expect(find.byType(AppDivider), findsOneWidget);
    });
  }

  testWidgets('photos, garments and outfits share one row of equal thumbnails '
      'that scrolls, each named for removal', (tester) async {
    applyLayoutCase(tester, layoutCases.first);
    AssistantAttachment? removed;
    await pumpBar(tester, onRemove: (a) => removed = a);
    final semantics = tester.ensureSemantics();
    await tester.pump();

    final sizes = {
      for (final key in _mixed.take(3))
        tester.getSize(find.byKey(ObjectKey(key))),
    };
    expect(sizes, {const Size.square(AssistantAttachmentThumbnail.size)});
    // An outfit without a try-on photo shows its garments.
    expect(find.byKey(GarmentCollage.cellKey(_shirt)), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Remove White Shirt'));
    expect(removed, same(_mixed[1]));

    await tester.drag(
      find.byType(AssistantAttachmentStrip),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expectWithin(
      tester,
      find.byKey(ObjectKey(_mixed.last)),
      find.byType(AssistantAttachmentStrip),
    );
    semantics.dispose();
  });

  testWidgets('without photos the "+" menu lists Closet and Outfits only', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showAssistantAttachmentSheet(context, photos: false),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Closet'), findsOneWidget);
    expect(find.text('Outfits'), findsOneWidget);
    expect(find.text('Camera'), findsNothing);
    expect(find.text('Photos'), findsNothing);
  });

  testWidgets('while listening the field says so and the mic stops it', (
    tester,
  ) async {
    await pumpBar(tester, attachments: const [], listening: true);
    expect(find.text('Listening…'), findsOneWidget);
    expect(find.byTooltip('Stop voice input'), findsOneWidget);
    expect(find.byTooltip('Voice input'), findsNothing);
  });

  testWidgets('Send takes the mic\'s place once there is text, at its size', (
    tester,
  ) async {
    final mic = find.byTooltip('Voice input');
    final send = find.byTooltip('Send');
    Size disc(Finder button) => tester.getSize(
      find.descendant(of: button, matching: find.byType(Container)).last,
    );
    final controller = await pumpBar(tester, attachments: const []);
    expect(send, findsNothing);
    final micRect = tester.getRect(mic);
    final micDisc = disc(mic);

    controller.text = 'Hi';
    await tester.pumpAndSettle();
    expect(mic, findsNothing);
    expect(tester.getRect(send), micRect);
    expect(disc(send), micDisc);

    controller.clear();
    await tester.pumpAndSettle();
    expect(mic, findsOneWidget);
    expect(send, findsNothing);
  });

  testWidgets('attachments alone can be sent, with the mic still beside', (
    tester,
  ) async {
    var sent = 0;
    final controller = await pumpBar(tester, onSend: () => sent++);
    expect(find.byTooltip('Voice input'), findsOneWidget);
    await tester.tap(find.byTooltip('Send'));
    expect(sent, 1);

    controller.text = 'Hi';
    await tester.pumpAndSettle();
    expect(find.byTooltip('Voice input'), findsNothing);
    expect(find.byTooltip('Send'), findsOneWidget);
  });

  testWidgets('a paused assistant offers no Send for attachments', (
    tester,
  ) async {
    await pumpBar(tester, enabled: false);
    expect(find.byTooltip('Send'), findsNothing);
  });

  testWidgets('while listening the mic stays beside Send, to stop it', (
    tester,
  ) async {
    await pumpBar(tester, attachments: const [], listening: true, text: 'Hi');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stop voice input'), findsOneWidget);
    expect(find.byTooltip('Send'), findsOneWidget);
  });

  testWidgets('a tap right after Send takes the mic\'s place does nothing', (
    tester,
  ) async {
    var sent = 0;
    final controller = await pumpBar(
      tester,
      attachments: const [],
      onSend: () => sent++,
    );
    final spot = tester.getCenter(find.byTooltip('Voice input'));
    controller.text = 'Hi';
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(spot);
    expect(sent, 0);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(spot);
    expect(sent, 1);
  });

  testWidgets('Stop takes the mic\'s place while a reply streams', (
    tester,
  ) async {
    await pumpBar(tester, attachments: const [], replying: true);
    expect(find.byTooltip('Stop'), findsOneWidget);
    expect(find.byTooltip('Voice input'), findsNothing);
  });

  testWidgets('while the assistant is paused "+" does nothing', (tester) async {
    var adds = 0;
    await pumpBar(tester, enabled: false, onAdd: () => adds++);
    await tester.tap(find.byTooltip('Add to message'), warnIfMissed: false);
    expect(adds, 0);
  });

  for (final c in layoutCases) {
    testWidgets('the price sits before the mic, and before Send: '
        '${describeCase(c)}', (tester) async {
      applyLayoutCase(tester, c);
      final controller = await pumpBar(tester, attachments: const []);
      expect(tester.takeException(), isNull);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(AssistantInputBar)),
      );
      final price = find.text('Free');
      expect(isTruncated(tester, price), isFalse);
      expect(renderedLineCount(tester, price), 1);
      expect(find.byTooltip('10 free messages left'), findsOneWidget);
      expect(
        tester.getRect(price).left,
        greaterThanOrEqualTo(tester.getRect(find.byType(TextField)).right),
      );
      expect(
        tester.getRect(price).right,
        lessThan(tester.getRect(find.byTooltip(l10n.assistantVoiceInput)).left),
      );

      controller.text = 'Hi';
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(isTruncated(tester, price), isFalse);
      expect(
        tester.getRect(price).right,
        lessThan(tester.getRect(find.byTooltip(l10n.assistantSend)).left),
      );
    });
  }

  test('one point is singular', () {
    final l10n = AppLocalizationsEn();
    expect(l10n.assistantMessageCost(1), '1 point per message');
    expect(l10n.assistantMessageCost(2), '2 points per message');
    expect(l10n.assistantFreeMessagesLeft(1), '1 free message left');
  });
}
