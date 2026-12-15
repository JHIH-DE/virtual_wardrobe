// Wardrobe Insights end to end: the real app against a local backend on an
// isolated, freshly seeded database. Opt-in; see integration_test/README.md.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:uwearis/app/app.dart';
import 'package:uwearis/app/wardrobe_shell.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/providers/unstyled_garments_provider.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/core/utils/crash_handler.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/features/pages/common/login_page.dart';
import 'package:uwearis/features/pages/wardrobe/garment_details_page.dart';
import 'package:uwearis/features/pages/wardrobe/wardrobe_insights_page.dart';
import 'package:uwearis/features/widgets/common/fields/chip_tab_row.dart';
import 'package:uwearis/features/widgets/common/fields/selectable_chip.dart';
import 'package:uwearis/features/widgets/common/wardrobe_nav_bar.dart';
import 'package:uwearis/features/widgets/garment/category_selector.dart';

// The seed's synthetic accounts (scripts/e2e/wardrobe_insights/seed.py in the
// backend repo) and their garment ids, which a reset seed makes fixed.
const _userA = 990001;
const _userB = 990002;
const _jacket = 5;
const _sneakers = 6;
const _shorts = 8;

/// The seed was given real photos (`--image-objects`): check the image cache.
const _realImages = bool.fromEnvironment('WI_E2E_REAL_IMAGES');

/// Optional host folder for screenshots (simulator only).
const _shotsDir = String.fromEnvironment('WI_E2E_SHOTS');

const _loopback = {'127.0.0.1', 'localhost', '10.0.2.2'};

final _results = <String>[];

void _check(String name, bool ok, [Object? detail]) {
  final line = '${ok ? 'PASS' : 'FAIL'} $name${ok ? '' : '  ($detail)'}';
  _results.add(line);
  // ignore: avoid_print
  print('WI $line');
}

void _skip(String name, String why) {
  // ignore: avoid_print
  print('WI SKIP $name ($why)');
}

Future<({String access, String refresh})> _devToken(int userId) async {
  final res = await http.post(
    Uri.parse('${AppConfig.fullApiUrl}/auth/dev-token'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({'user_id': userId}),
  );
  if (res.statusCode != 200) {
    throw StateError('dev-token for $userId: HTTP ${res.statusCode}');
  }
  final data = (jsonDecode(res.body) as Map)['data'] as Map;
  return (
    access: data['access_token'] as String,
    refresh: data['refresh_token'] as String,
  );
}

Future<void> _idle(WidgetTester t, int ms) async {
  final end = DateTime.now().add(Duration(milliseconds: ms));
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<bool> _waitFor(
  WidgetTester t,
  bool Function() done, {
  int seconds = 20,
  void Function()? eachFrame,
}) async {
  final end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    await t.pump(const Duration(milliseconds: 50));
    eachFrame?.call();
    if (done()) return true;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return false;
}

bool _shows(Finder f) => f.evaluate().isNotEmpty;

Finder _inCard(String title, Finder f) => find.descendant(
  of: find.ancestor(
    of: find.text(title),
    matching: find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'AppCardShell',
    ),
  ),
  matching: f,
);

ScrollableState _pageScroll(WidgetTester t) => t.state<ScrollableState>(
  find
      .descendant(
        of: find.byType(WardrobeInsightsPage),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      )
      .first,
);

ScrollableState _carousel(WidgetTester t) => t.state<ScrollableState>(
  find.descendant(
    of: find.byType(UnstyledCarousel),
    matching: find.byType(Scrollable),
  ),
);

List<int> _cardIds(WidgetTester t) => [
  for (final e in find.byType(UnstyledGarmentCard).evaluate())
    (e.widget as UnstyledGarmentCard).garment.id,
];

Future<void> _toBottom(WidgetTester t) async {
  for (var i = 0; i < 5; i++) {
    final p = _pageScroll(t).position;
    p.jumpTo(p.maxScrollExtent);
    await _idle(t, 150);
  }
}

Future<void> _tapUnstyledCategory(WidgetTester t, String label) async {
  final row = _inCard(
    'Not Yet Styled',
    find.byType(ChipTabRow<GarmentCategory?>),
  );
  final chip = find.descendant(
    of: row,
    matching: find.widgetWithText(SelectableChip, label),
  );
  await t.scrollUntilVisible(
    chip,
    label == 'All' ? -80 : 80,
    scrollable: find.descendant(of: row, matching: find.byType(Scrollable)),
  );
  // A chip only partly in view can miss the tap; bring all of it in.
  await t.ensureVisible(chip);
  await _idle(t, 300);
  await t.tap(chip);
  await _idle(t, 200);
  if (!t.widget<SelectableChip>(chip).selected) {
    throw StateError('chip $label not selected after tap');
  }
}

/// iOS returns a blank image from takeScreenshot, so this paints the app's
/// own layer tree into a PNG.
Future<void> _shot(WidgetTester t, String name) async {
  if (_shotsDir.isEmpty) return;
  await _idle(t, 300);
  final view = t.binding.renderViews.first;
  // ignore: invalid_use_of_protected_member
  final layer = view.debugLayer! as OffsetLayer;
  final image = await layer.toImage(
    Offset.zero & view.flutterView.physicalSize,
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('$_shotsDir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
}

/// Whether Overview shows [text]: at the page's bottom it isn't built.
Future<bool> _overviewShows(WidgetTester t, String text) async {
  _pageScroll(t).position.jumpTo(0);
  final ok = await _waitFor(
    t,
    () => _shows(_inCard('Wardrobe Overview', find.text(text))),
    seconds: 10,
  );
  await _toBottom(t);
  return ok;
}

Future<void> _openCloset(WidgetTester t) async {
  await _waitFor(t, () => _shows(find.byType(WardrobeShellScope)));
  t
      .widget<WardrobeShellScope>(find.byType(WardrobeShellScope))
      .selectTab(WardrobeTab.closet);
  await _idle(t, 500);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Wardrobe Insights against a local seeded backend', (t) async {
    final host = Uri.parse(AppConfig.fullApiUrl).host;
    if (!_loopback.contains(host)) {
      fail('refusing: BASE_URL must point at a local backend, not $host');
    }
    // Crash reporting as the app sets it up; the test keeps its own hooks.
    final onError = FlutterError.onError;
    final onPlatformError = PlatformDispatcher.instance.onError;
    await GlobalErrorHandler.initialize();
    FlutterError.onError = onError;
    PlatformDispatcher.instance.onError = onPlatformError;
    await AuthStorage.clear();
    final a = await _devToken(_userA);
    await AuthStorage.startSession(
      accessToken: a.access,
      refreshToken: a.refresh,
    );

    t.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    await t.pumpWidget(const ProviderScope(child: App()));
    _check(
      'app boots signed in',
      await _waitFor(t, () => _shows(find.byType(WardrobeShell))),
    );
    await _openCloset(t);
    _check(
      'Closet opens',
      await _waitFor(t, () => _shows(find.byTooltip('Wardrobe Insights'))),
    );
    await _idle(t, 1500);

    // My Closet state to come back to: Bottom.
    await t.tap(
      find.descendant(
        of: find.byType(CategorySelector),
        matching: find.text('Bottom'),
      ),
    );
    await _idle(t, 800);

    await t.tap(find.byTooltip('Wardrobe Insights'));
    _check(
      'Insights opens',
      await _waitFor(t, () => _shows(find.text('Wardrobe Overview'))),
    );
    await _idle(t, 1500);
    _check(
      'Overview total 8',
      _shows(_inCard('Wardrobe Overview', find.text('8'))),
    );
    _check(
      'Outfit combinations 3',
      _shows(_inCard('Wardrobe Overview', find.text('3'))),
    );
    _check('styled/unstyled 5 · 3', _shows(find.text('5 styled · 3 unstyled')));
    await _shot(t, '01_overview_palette');

    final toggle = find.textContaining('Show All Colors');
    if (_shows(toggle)) {
      await t.ensureVisible(toggle);
      await t.tap(toggle);
      await _idle(t, 500);
    }
    _check(
      'palette lists 8 colours',
      find.byType(ColorSwatchDot).evaluate().length >= 8,
      find.byType(ColorSwatchDot).evaluate().length,
    );

    await _toBottom(t);
    _check(
      'Not Yet Styled shows 3 items',
      await _waitFor(t, () => _shows(find.text('3 items'))),
    );
    _check(
      'cards in created order',
      _cardIds(t).join(',') == '$_jacket,$_sneakers,$_shorts',
      _cardIds(t),
    );

    if (_realImages) {
      // The sneakers' object doesn't exist in the bucket; the others do.
      _check(
        'missing object → broken-image icon',
        await _waitFor(
          t,
          () => _shows(
            find.descendant(
              of: find.byType(UnstyledCarousel),
              matching: find.byIcon(Icons.broken_image),
            ),
          ),
        ),
      );
      await _idle(t, 3000);
      final jacketKey = t
          .widget<UnstyledGarmentCard>(find.byType(UnstyledGarmentCard).first)
          .garment
          .imageCacheKey!;
      _check(
        'photo in the disk cache under image_cache_key',
        await DefaultCacheManager().getFileFromCache(jacketKey) != null,
      );
      final other = await DefaultCacheManager()
          .getFileStream(
            'https://storage.googleapis.com/e2e-other-signature.jpg',
            key: jacketKey,
          )
          .firstWhere((r) => r is FileInfo);
      _check(
        'a re-signed URL with the same key is a cache hit',
        (other as FileInfo).source == FileSource.Cache,
        other.source,
      );
      final broken = find
          .descendant(
            of: find.byType(UnstyledCarousel),
            matching: find.byIcon(Icons.broken_image),
          )
          .evaluate()
          .length;
      _check('exactly one broken card', broken == 1, broken);
    } else {
      _skip('image cache', 'seed without --image-objects');
    }
    await _shot(t, '02_not_yet_styled');

    // A horizontal drag scrolls the carousel only; a vertical one the page.
    final pageBefore = _pageScroll(t).position.pixels;
    await t.drag(find.byType(UnstyledCarousel), const Offset(-200, 0));
    await _idle(t, 600);
    _check(
      'horizontal drag stays in the carousel',
      _pageScroll(t).position.pixels == pageBefore,
    );
    await t.drag(find.byType(UnstyledCarousel), const Offset(0, 250));
    await _idle(t, 600);
    _check(
      'vertical drag on the carousel scrolls the page',
      _pageScroll(t).position.pixels < pageBefore,
    );
    await _toBottom(t);
    _carousel(t).position.jumpTo(0);
    await _idle(t, 300);

    // Garment Details: two quick taps open one page.
    final jacket = find.text('Patchwork Jacket');
    await t.tap(jacket);
    await t.tap(jacket, warnIfMissed: false);
    _check(
      'Garment Details opens',
      await _waitFor(t, () => _shows(find.byType(GarmentDetailsPage))),
    );
    await _idle(t, 1500);
    _check(
      'one Garment Details, for the jacket',
      find.byType(GarmentDetailsPage).evaluate().length == 1 &&
          t
                  .widget<GarmentDetailsPage>(find.byType(GarmentDetailsPage))
                  .initialGarment
                  .id ==
              _jacket,
    );
    await t.pageBack();
    _check(
      'back on Insights',
      await _waitFor(
        t,
        () =>
            _shows(find.text('Not Yet Styled')) &&
            !_shows(find.byType(GarmentDetailsPage)),
      ),
    );

    // Changes through the app's own services (real HTTP and their events).
    await _toBottom(t);
    await _tapUnstyledCategory(t, 'Outer');
    _check(
      'Outer: the jacket, 1 item',
      await _waitFor(t, () => _shows(find.text('1 item'))) &&
          _cardIds(t).join(',') == '$_jacket',
    );
    await GarmentService().setHidden(_jacket, isHidden: true);
    _check(
      'hide jacket → Outer tab gone, Not Yet Styled back on All',
      await _waitFor(
        t,
        () =>
            !_shows(
              _inCard(
                'Not Yet Styled',
                find.widgetWithText(SelectableChip, 'Outer'),
              ),
            ) &&
            _shows(find.text('2 items')),
      ),
    );
    _check('… Overview total 7', await _overviewShows(t, '7'));
    _check(
      '… Not Yet Styled on All',
      t
          .widget<SelectableChip>(
            _inCard(
              'Not Yet Styled',
              find.widgetWithText(SelectableChip, 'All'),
            ),
          )
          .selected,
    );
    _check(
      '… Color Palette still on All',
      t
          .widget<SelectableChip>(
            _inCard(
              'Color Palette',
              find.widgetWithText(SelectableChip, 'All'),
            ),
          )
          .selected,
    );
    await GarmentService().setHidden(_jacket, isHidden: false);
    _check(
      'unhide → jacket back, still on All',
      await _waitFor(t, () => _shows(find.text('Patchwork Jacket'))) &&
          t
              .widget<SelectableChip>(
                _inCard(
                  'Not Yet Styled',
                  find.widgetWithText(SelectableChip, 'All'),
                ),
              )
              .selected,
    );

    final group = await OutfitService().createGroup();
    await OutfitService().createManualOutfit(
      garmentIds: [_jacket, _sneakers],
      groupId: group,
    );
    _check(
      'Manual outfit → 1 unstyled, 4 combinations',
      await _waitFor(t, () => _shows(find.text('1 item'))) &&
          await _overviewShows(t, '4'),
      _cardIds(t),
    );
    _check(
      '… only the shorts are left',
      _cardIds(t).join(',') == '$_shorts',
      _cardIds(t),
    );
    await OutfitService().deleteGroup(group);
    _check(
      'delete that outfit → back to 3',
      await _waitFor(t, () => _shows(find.text('3 items'))),
    );

    // Pull to refresh.
    _pageScroll(t).position.jumpTo(0);
    await _idle(t, 200);
    await t.fling(find.text('Wardrobe Overview'), const Offset(0, 400), 1000);
    await _idle(t, 2500);
    _check(
      'pull to refresh keeps the page',
      _shows(find.text('Wardrobe Overview')) && !_shows(find.byType(SnackBar)),
    );

    // Back on My Closet: its category is still Bottom.
    await t.pageBack();
    await _idle(t, 1000);
    _check(
      'My Closet kept Bottom',
      t
              .widget<CategorySelector>(find.byType(CategorySelector))
              .selectedCategory ==
          GarmentCategory.bottom,
    );

    // Sign out, then sign in as B the way the app does.
    final shellContext = t.element(find.byType(WardrobeShell));
    await clearSignedInSession();
    if (!shellContext.mounted) fail('shell gone before sign-out');
    Navigator.of(shellContext).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
    await _idle(t, 1000);
    final b = await _devToken(_userB);
    await AuthStorage.startSession(
      accessToken: b.access,
      refreshToken: b.refresh,
    );
    final loginContext = t.element(find.byType(LoginPage));
    invalidateSignedInProviders(loginContext);
    Navigator.of(
      loginContext,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const WardrobeShell()));
    await _waitFor(t, () => _shows(find.byType(WardrobeShell)));
    await _openCloset(t);
    await _waitFor(t, () => _shows(find.byTooltip('Wardrobe Insights')));
    await _idle(t, 1500);
    await t.tap(find.byTooltip('Wardrobe Insights'));
    var leaked = false;
    void watchForA() {
      if (_shows(find.text('Patchwork Jacket')) ||
          _shows(find.text('5 styled · 3 unstyled'))) {
        leaked = true;
      }
    }

    _check(
      'B sees its own counts (173)',
      await _waitFor(
        t,
        () => _shows(_inCard('Wardrobe Overview', find.text('173'))),
        eachFrame: watchForA,
      ),
    );
    await _toBottom(t);
    await _waitFor(
      t,
      () => _shows(find.text('171 items')),
      eachFrame: watchForA,
    );
    _check('no frame showed account A', !leaked);
    _check('B Not Yet Styled total 171', _shows(find.text('171 items')));

    // Paging past 100: scroll to the end until everything is loaded.
    final container = ProviderScope.containerOf(
      t.element(find.byType(WardrobeInsightsPage)),
    );
    UnstyledGarments? list() =>
        container.read(unstyledGarmentsProvider(null)).value;
    for (var i = 0; i < 60 && (list()?.hasMore ?? true); i++) {
      final p = _carousel(t).position;
      p.jumpTo(p.maxScrollExtent);
      await _idle(t, 300);
    }
    final loaded = [for (final g in list()!.items) g.id];
    _check('paged to the end: 171 loaded', loaded.length == 171, loaded.length);
    _check('no duplicate id across pages', loaded.toSet().length == 171);
    // B's Tops are ids 12–143; 12 and 13 are in its one outfit.
    _check(
      'order is created_at ASC, id ASC',
      loaded.take(130).join(',') ==
          [for (var i = 14; i <= 143; i++) i].join(','),
    );
    await _shot(t, '03_account_b_paged');

    // zh-TW at 2× text.
    t.platformDispatcher.localesTestValue = const [Locale('zh', 'TW')];
    t.platformDispatcher.textScaleFactorTestValue = 2.0;
    await _idle(t, 1500);
    _pageScroll(t).position.jumpTo(0);
    await _idle(t, 800);
    await _shot(t, '04_zh_tw_2x_top');
    await _toBottom(t);
    await _idle(t, 1500);
    await _shot(t, '05_zh_tw_2x_not_yet_styled');
    _check('no layout exception at 2× zh-TW', t.takeException() == null);
    t.platformDispatcher.clearAllTestValues();

    final failed = _results.where((r) => r.startsWith('FAIL')).toList();
    // ignore: avoid_print
    print('WI SUMMARY ${failed.length} failed of ${_results.length}');
    expect(failed, isEmpty);
  });
}
