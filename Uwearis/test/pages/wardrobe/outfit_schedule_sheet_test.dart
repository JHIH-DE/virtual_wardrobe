import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:uwearis/core/providers/garments_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_schedule_sheet.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_version_picker_page.dart';
import 'package:uwearis/features/pages/wardrobe/assistant_page.dart';
import 'package:uwearis/features/widgets/common/buttons/action_button.dart';
import 'package:uwearis/features/widgets/common/images/dashed_add_box.dart';
import 'package:uwearis/features/widgets/outfit/outfit_card.dart';
import 'package:uwearis/features/widgets/outfit/outfit_image.dart';
import 'package:uwearis/features/widgets/outfit/outfit_pin_calendar.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);

Map<String, dynamic> _pinJson(DateTime day, int outfitId, String name) => {
  'date': dailyOutfitDateKey(day),
  'outfit_id': outfitId,
  'outfit_group_id': 3,
  'name': name,
  'image_url': null,
  'garment_ids': [],
  'pin_status': 'applied',
};

Outfit _version(int id) => Outfit(
  id: id,
  groupId: 3,
  name: 'Office v$id',
  imageUrl: '',
  isFavorite: id == 1,
);

/// Serves [pins] for any month and the pin writes, logged as `METHOD path`.
({MockClient client, List<String> log}) _backend({
  List<Map<String, dynamic>> pins = const [],
}) {
  final log = <String>[];
  final client = MockClient((request) async {
    if (!request.url.path.contains('/daily_outfits')) {
      return http.Response('', 404);
    }
    final tail = request.url.path.split('/daily_outfits').last;
    if (request.method == 'GET' && tail == '/pins') {
      final month = request.url.queryParameters['from']!.substring(0, 7);
      return jsonResponse(
        envelope({
          'pins': [
            for (final p in pins)
              if ((p['date'] as String).startsWith(month)) p,
          ],
        }),
      );
    }
    if (request.method == 'PUT') {
      final id = (jsonDecode(request.body) as Map)['outfit_id'] as int;
      log.add('PUT $tail $id');
      final date = DateTime.parse(tail.split('/')[1]);
      return jsonResponse(
        envelope({
          'pin': _pinJson(date, id, 'Office v$id'),
          'daily_outfit': null,
        }),
      );
    }
    log.add('${request.method} $tail');
    return jsonResponse(envelope({'pin': null, 'daily_outfit': null}));
  });
  return (client: client, log: log);
}

// pageSheet pads its content 20 on each side.
const _sheetBody = Scaffold(
  body: Padding(
    padding: EdgeInsets.symmetric(horizontal: 20),
    child: OutfitScheduleSheetContent(),
  ),
);

void main() {
  setUp(setUpFakeAuth);

  Future<void> pumpSchedule(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      _sheetBody,
      overrides: [
        outfitsProvider.overrideWith(
          () => SeededOutfitsNotifier.groups([
            OutfitGroup(
              groupId: 3,
              name: 'Office',
              coverOutfitId: 1,
              versions: [_version(1), _version(2)],
            ),
          ], refreshReseeds: true),
        ),
        garmentsProvider.overrideWith(
          () => SeededGarmentsNotifier(const [], refreshReseeds: true),
        ),
      ],
    );
    await tester.pump();
    await tester.pump();
  }

  Finder day(int d) => find.descendant(
    of: find.byType(OutfitPinCalendar),
    matching: find.text('$d'),
  );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Today's outfit if it's planned, else its "+" (the first one: every
  /// later day has one too).
  Future<void> tapToday(WidgetTester tester) async {
    final thumbnail = find.descendant(
      of: find.byType(OutfitPinCalendar),
      matching: find.byType(OutfitImage),
    );
    await tester.tap(
      thumbnail.evaluate().isNotEmpty
          ? thumbnail
          : find.byType(DashedAddBox).first,
    );
    await settle(tester);
  }

  testWidgets('a planned day opens its outfit, with Change and Remove', (
    tester,
  ) async {
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      expect(find.byType(OutfitCard), findsNothing);

      await tapToday(tester);

      final dialog = find.byType(Dialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Office v1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialog,
          matching: find.text(DateFormat.MMMEd('en').format(_today)),
        ),
        findsOneWidget,
      );
      expect(find.text('View Details'), findsOneWidget);
      expect(find.text('Change Outfit'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
    }, () => backend.client);
  });

  testWidgets('an empty day picks an outfit, then a version, and pins it', (
    tester,
  ) async {
    final backend = _backend();
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tapToday(tester);
      expect(find.byType(OutfitCard), findsOneWidget);

      await tester.tap(find.byType(OutfitCard));
      await settle(tester);
      expect(find.byType(OutfitVersionPickerPage), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-800, 0));
      await settle(tester);
      await tester.tap(find.text('Plan for This Day'));
      await settle(tester);

      expect(backend.log, ['PUT /${dailyOutfitDateKey(_today)}/pin 2']);
      expect(find.byType(OutfitScheduleSheetContent), findsOneWidget);
      expect(find.byType(OutfitCard), findsNothing);
    }, () => backend.client);
  });

  testWidgets('View Details opens the full version from My Outfits', (
    tester,
  ) async {
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tapToday(tester);
      await tester.tap(find.text('View Details'));
      await settle(tester);

      final page = tester.widget<OutfitDetailsPage>(
        find.byType(OutfitDetailsPage),
      );
      expect(page.outfit.id, 1);
      expect(page.outfit.isFavorite, isTrue);
      expect(page.group?.groupId, 3);
    }, () => backend.client);
  });

  testWidgets('View Details of an outfit not in My Outfits says so', (
    tester,
  ) async {
    final backend = _backend(pins: [_pinJson(_today, 99, 'Gone')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tapToday(tester);
      await tester.tap(find.text('View Details'));
      await settle(tester);

      expect(find.byType(OutfitDetailsPage), findsNothing);
      expect(
        find.text("Couldn't load this outfit. Please try again."),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
    }, () => backend.client);
  });

  testWidgets('tapping a date opens nothing, planned or not', (tester) async {
    final tomorrow = _today.add(const Duration(days: 1));
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tester.tap(day(_today.day));
      await settle(tester);
      expect(find.byType(Dialog), findsNothing);

      if (tomorrow.month == _today.month) {
        await tester.tap(day(tomorrow.day));
        await settle(tester);
        expect(find.byType(OutfitCard), findsNothing);
      }
      expect(backend.log, isEmpty);
    }, () => backend.client);
  });

  testWidgets('Change Outfit replaces the day without asking again', (
    tester,
  ) async {
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tapToday(tester);
      await tester.tap(find.text('Change Outfit'));
      await settle(tester);
      await tester.tap(find.byType(OutfitCard));
      await settle(tester);
      await tester.drag(find.byType(PageView), const Offset(-800, 0));
      await settle(tester);
      await tester.tap(find.text('Plan for This Day'));
      await settle(tester);

      expect(find.text('Replace the Planned Outfit?'), findsNothing);
      expect(backend.log, ['PUT /${dailyOutfitDateKey(_today)}/pin 2']);
    }, () => backend.client);
  });

  testWidgets('Remove asks, then removes the day', (tester) async {
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      await tapToday(tester);
      await tester.tap(find.text('Remove'));
      await settle(tester);
      expect(find.text('Remove From This Day?'), findsOneWidget);

      await tester.tap(find.text('Remove').last);
      await settle(tester);

      expect(backend.log, ['DELETE /${dailyOutfitDateKey(_today)}/pin']);
      expect(find.byType(Dialog), findsNothing);
    }, () => backend.client);
  });

  testWidgets('starts at this month, and past days open nothing', (
    tester,
  ) async {
    final backend = _backend();
    await http.runWithClient(() async {
      await pumpSchedule(tester);
      final back = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_left),
          matching: find.byType(IconButton),
        ),
      );
      expect(back.onPressed, isNull);

      if (_today.day > 1) {
        await tester.tap(day(1));
        await settle(tester);
        expect(find.byType(OutfitCard), findsNothing);
        expect(find.byType(Dialog), findsNothing);
      }
      expect(backend.log, isEmpty);
    }, () => backend.client);
  });

  testWidgets('the assistant\'s Schedule an outfit opens it', (tester) async {
    final backend = _backend();
    await http.runWithClient(() async {
      await pumpApp(
        tester,
        const AssistantPage(),
        overrides: [
          outfitsProvider.overrideWith(
            () => SeededOutfitsNotifier([], refreshReseeds: true),
          ),
          garmentsProvider.overrideWith(
            () => SeededGarmentsNotifier([], refreshReseeds: true),
          ),
        ],
      );
      await tester.pump();
      await tester.tap(find.text('Schedule an outfit'));
      await settle(tester);

      expect(find.byType(OutfitScheduleSheetContent), findsOneWidget);
    }, () => backend.client);
  });

  group('layout', () {
    setUpAll(loadAppFont);
    for (final c in layoutCases) {
      testWidgets('a planned day\'s outfit fits at ${describeCase(c)}', (
        tester,
      ) async {
        final backend = _backend(pins: [_pinJson(_today, 1, 'Office v1')]);
        await http.runWithClient(() async {
          applyLayoutCase(tester, c, height: 2400);
          await pumpApp(
            tester,
            _sheetBody,
            overrides: [
              outfitsProvider.overrideWith(
                () => SeededOutfitsNotifier([], refreshReseeds: true),
              ),
              garmentsProvider.overrideWith(
                () => SeededGarmentsNotifier(const [], refreshReseeds: true),
              ),
            ],
          );
          await tester.pump();
          await tester.pump();
          await tester.tap(
            find.descendant(
              of: find.byType(OutfitPinCalendar),
              matching: find.byType(OutfitImage),
            ),
          );
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(ActionButton),
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }, () => backend.client);
      });
    }
  });
}
