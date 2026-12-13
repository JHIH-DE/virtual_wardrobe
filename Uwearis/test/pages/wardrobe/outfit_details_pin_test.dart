import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:uwearis/core/providers/outfit_pins_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/daily_outfit_pin.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';
import 'package:uwearis/features/pages/wardrobe/outfit_details_page.dart';
import 'package:uwearis/features/widgets/common/images/dashed_add_box.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:uwearis/features/widgets/outfit/outfit_pin_calendar.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/seeded_notifiers.dart';
import '../../helpers/widget_harness.dart';

final _now = DateTime.now();
final _today = DateTime(_now.year, _now.month, _now.day);
DateTime _inDays(int days) =>
    DateTime(_today.year, _today.month, _today.day + days);
String _label(DateTime day) => DateFormat.MMMEd('en').format(day);

Outfit _outfit({List<DateTime>? pinnedDates = const []}) => Outfit(
  id: 1,
  groupId: 3,
  name: 'Office',
  imageUrl: 'https://img.example/1.png',
  pinnedDates: pinnedDates,
);

Map<String, dynamic> _pinJson(DateTime day, int outfitId, String name) => {
  'date': dailyOutfitDateKey(day),
  'outfit_id': outfitId,
  'outfit_group_id': outfitId == 9 ? 109 : 3,
  'name': name,
  'image_url': 'https://img.example/$outfitId.png',
  'image_cache_key': 'k$outfitId',
  'garment_ids': [],
  'temperature_bands': ['cool'],
  'pin_status': 'applied',
};

/// Serves the month's [pins], the pin writes (logged as `METHOD path`) and
/// a failing group fetch (the seed version stays). [pinError] answers PUT.
({MockClient client, List<String> log}) _backend({
  List<Map<String, dynamic>> pins = const [],
  http.Response? pinError,
  Map<String, dynamic>? dailyOutfit,
}) {
  final log = <String>[];
  final client = MockClient((request) async {
    final path = request.url.path;
    if (!path.contains('/daily_outfits/')) {
      return jsonResponse(envelope({'items': []}), status: 500);
    }
    final tail = path.split('/daily_outfits').last;
    if (request.method == 'GET' && tail == '/pins') {
      return jsonResponse(envelope({'pins': pins}));
    }
    log.add('${request.method} $tail');
    final date = DateTime.parse(tail.split('/')[1]);
    if (request.method == 'PUT') {
      if (pinError != null) return pinError;
      final id = (jsonDecode(request.body) as Map)['outfit_id'] as int;
      return jsonResponse(
        envelope({
          'pin': _pinJson(date, id, 'Office'),
          'daily_outfit': dailyOutfit,
        }),
      );
    }
    return jsonResponse(envelope({'pin': null, 'daily_outfit': null}));
  });
  return (client: client, log: log);
}

void main() {
  setUp(setUpFakeAuth);

  Future<void> pumpPage(WidgetTester tester, Outfit outfit) async {
    tester.view.physicalSize = const Size(1000, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      OutfitDetailsPage(outfit: outfit),
      overrides: [
        outfitsProvider.overrideWith(() => SeededOutfitsNotifier([outfit])),
      ],
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> openWearOnADay(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Schedule'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Taps the day's "+" box or thumbnail, under its number (the number
  /// itself isn't tappable).
  Future<void> tapDay(WidgetTester tester, DateTime day) async {
    final number = find.descendant(
      of: find.byType(OutfitPinCalendar),
      matching: find.text('${day.day}'),
    );
    await tester.tapAt(tester.getCenter(number) + const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('the header says Planned, without a date, for upcoming days', (
    tester,
  ) async {
    final client = _backend().client;
    await http.runWithClient(() async {
      await pumpPage(
        tester,
        _outfit(pinnedDates: [_inDays(-1), _inDays(2), _inDays(5)]),
      );

      expect(find.text('Planned'), findsOneWidget);
      expect(find.textContaining('Planned ·'), findsNothing);
    }, () => client);
  });

  testWidgets('a pin change during a tag save survives its rollback', (
    tester,
  ) async {
    final patch = Completer<http.Response>();
    final day = _inDays(3);
    final client = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'PATCH' && path.endsWith('/outfit/3/1')) {
        return patch.future;
      }
      if (request.method == 'PUT' && path.endsWith('/pin')) {
        return jsonResponse(
          envelope({'pin': _pinJson(day, 1, 'Office'), 'daily_outfit': null}),
        );
      }
      if (path.endsWith('/daily_outfits/pins')) {
        return jsonResponse(envelope({'pins': []}));
      }
      return jsonResponse(envelope({'items': []}), status: 500);
    });
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit().copyWith(style: const ['street']));
      await tester.tap(find.byIcon(Icons.sell_outlined));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Classic'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Classic'), findsOneWidget, reason: 'optimistic');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(OutfitDetailsPage)),
      );
      await container
          .read(outfitPinsProvider(pinMonthOf(day)).notifier)
          .pinOutfit(day, 1);
      await tester.pump();
      expect(find.text('Planned'), findsOneWidget);

      patch.complete(http.Response('{}', 500));
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.tap(find.byKey(AppDialog.dismissButtonKey));
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Classic'), findsNothing, reason: 'rolled back');
      expect(find.text('Planned'), findsOneWidget);
    }, () => client);
  });

  testWidgets('no header without upcoming planned days', (tester) async {
    final client = _backend().client;
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit(pinnedDates: [_inDays(-3)]));

      expect(find.textContaining('Planned ·'), findsNothing);
    }, () => client);
  });

  testWidgets('Wear on a Day opens like the Outfit Calendar: a page sheet '
      'with a close button and a "+" on each empty day, no description', (
    tester,
  ) async {
    final backend = _backend();
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());
      await openWearOnADay(tester);

      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byType(DashedAddBox), findsWidgets);
      expect(find.textContaining('first outfit shown that day'), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(OutfitPinCalendar), findsNothing);
      expect(backend.log, isEmpty);
    }, () => backend.client);
  });

  testWidgets('picking an empty day pins it and shows it in the header', (
    tester,
  ) async {
    final backend = _backend();
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());
      await openWearOnADay(tester);
      await tapDay(tester, _today);
      await tester.pump();

      expect(backend.log, ['PUT /${dailyOutfitDateKey(_today)}/pin']);
      expect(find.text('Planned for ${_label(_today)}'), findsOneWidget);
      expect(find.text('Planned'), findsOneWidget);
    }, () => backend.client);
  });

  testWidgets('pinning a day whose plan finds it unsuited says so', (
    tester,
  ) async {
    final backend = _backend(
      dailyOutfit: {
        'outfits': [
          {
            'outfit_id': 1,
            'group_id': 3,
            'is_pinned': true,
            'temperature_fit': 'outside',
          },
        ],
        'pin_status': 'applied',
        'pinned_outfit_id': 1,
      },
    );
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());
      await openWearOnADay(tester);
      await tapDay(tester, _today);
      await tester.pump();

      expect(
        find.text(
          'Planned for ${_label(_today)}, but it may not suit that '
          "day's temperature.",
        ),
        findsOneWidget,
      );
    }, () => backend.client);
  });

  testWidgets('a day planned with another outfit asks before replacing it', (
    tester,
  ) async {
    final backend = _backend(pins: [_pinJson(_today, 9, 'Rainy Day')]);
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());
      await openWearOnADay(tester);
      await tapDay(tester, _today);

      expect(find.text('Replace the Planned Outfit?'), findsOneWidget);
      expect(find.textContaining('“Rainy Day”'), findsOneWidget);
      expect(backend.log, isEmpty);

      await tester.tap(find.text('Replace'));
      await tester.pump();
      await tester.pump();

      expect(backend.log, ['PUT /${dailyOutfitDateKey(_today)}/pin']);
    }, () => backend.client);
  });

  testWidgets('its own day asks to remove it', (tester) async {
    final backend = _backend(pins: [_pinJson(_today, 1, 'Office')]);
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit(pinnedDates: [_today]));
      expect(find.text('Planned'), findsOneWidget);

      // The header opens the same sheet.
      await tester.tap(find.text('Planned'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tapDay(tester, _today);
      expect(find.text('Remove From This Day?'), findsOneWidget);

      await tester.tap(find.text('Remove'));
      await tester.pump();
      await tester.pump();

      expect(backend.log, ['DELETE /${dailyOutfitDateKey(_today)}/pin']);
      expect(find.text('Removed from ${_label(_today)}'), findsOneWidget);
      expect(find.textContaining('Planned ·'), findsNothing);
    }, () => backend.client);
  });

  testWidgets('a refused pin explains why', (tester) async {
    final backend = _backend(
      pinError: jsonResponse({
        'success': false,
        'message': 'x',
        'data': null,
        'error_code': 'OUTFIT_NOT_PINNABLE',
        'params': {'reason': 'garment_unavailable'},
      }, status: 400),
    );
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());
      await openWearOnADay(tester);
      await tapDay(tester, _today);
      await tester.pump();

      expect(
        find.text(
          "This outfit has an item that was deleted or that you don't own "
          "yet, so it can't be planned.",
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Planned ·'), findsNothing);
    }, () => backend.client);
  });

  testWidgets('Schedule sits in the photo menu, not the app bar', (
    tester,
  ) async {
    final client = _backend().client;
    await http.runWithClient(() async {
      await pumpPage(tester, _outfit());

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Schedule'), findsNothing);
      expect(find.text('Rename'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Regenerate Try-On'), findsOneWidget);
    }, () => client);
  });

  group('with several versions', () {
    Outfit version(int id, List<DateTime> dates) => Outfit(
      id: id,
      groupId: 3,
      name: 'Office',
      imageUrl: 'https://img.example/$id.png',
      pinnedDates: dates,
    );

    Future<void> pumpVersions(WidgetTester tester, int shownId) async {
      final versions = [
        version(1, [_inDays(2)]),
        version(2, []),
      ];
      tester.view.physicalSize = const Size(1000, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpApp(
        tester,
        OutfitDetailsPage(
          outfit: versions.firstWhere((v) => v.id == shownId),
          group: OutfitGroup(groupId: 3, versions: versions),
        ),
        overrides: [
          outfitsProvider.overrideWith(() => SeededOutfitsNotifier(versions)),
        ],
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the planned tag belongs to the version shown', (tester) async {
      final client = _backend().client;
      await http.runWithClient(() async {
        await pumpVersions(tester, 1);
        expect(find.text('Planned'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await pumpVersions(tester, 2);
        expect(find.text('Planned'), findsNothing);
      }, () => client);
    });

    testWidgets('Set as Cover is offered only on a version that is not '
        'already the cover', (tester) async {
      final client = _backend().client;
      Future<void> openMenu() async {
        await tester.tap(find.byIcon(Icons.more_horiz));
        await tester.pump(const Duration(milliseconds: 500));
      }

      await http.runWithClient(() async {
        // No cover set: the lowest id (version 1) represents the group.
        await pumpVersions(tester, 1);
        await openMenu();
        expect(find.text('Set as Cover'), findsNothing);

        await tester.pumpWidget(const SizedBox());
        await pumpVersions(tester, 2);
        await openMenu();
        expect(find.text('Set as Cover'), findsOneWidget);
      }, () => client);
    });

    testWidgets('a day held by another version asks to switch versions', (
      tester,
    ) async {
      final backend = _backend(pins: [_pinJson(_today, 1, 'Office')]);
      await http.runWithClient(() async {
        await pumpVersions(tester, 2);
        await openWearOnADay(tester);
        await tapDay(tester, _today);

        expect(
          find.text(
            '${_label(_today)} already has another version of this outfit '
            'planned. Wear this version instead?',
          ),
          findsOneWidget,
        );
      }, () => backend.client);
    });
  });
}
