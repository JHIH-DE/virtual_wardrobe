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
    bool listening = false,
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
                  onSend: () {},
                  onStop: () {},
                  enabled: enabled,
                  caption: '10 free messages left today',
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

  testWidgets('while the assistant is paused "+" does nothing', (tester) async {
    var adds = 0;
    await pumpBar(tester, enabled: false, onAdd: () => adds++);
    await tester.tap(find.byTooltip('Add to message'), warnIfMissed: false);
    expect(adds, 0);
  });

  test('one point is singular', () {
    final l10n = AppLocalizationsEn();
    expect(l10n.assistantMessageCost(1), '1 point per message');
    expect(l10n.assistantMessageCost(2), '2 points per message');
  });
}
