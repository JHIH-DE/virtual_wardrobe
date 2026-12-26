import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/features/widgets/common/overlays/app_dialog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/providers/points_provider.dart';
import 'package:uwearis/core/providers/profile_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/profile_service.dart';
import 'package:uwearis/core/utils/api_error_text.dart';
import 'package:uwearis/data/points.dart';
import 'package:uwearis/core/utils/base_model_generation_mixin.dart';
import 'package:uwearis/data/profile_data.dart';
import 'package:uwearis/data/user_profile.dart';
import 'package:uwearis/features/pages/settings/my_outfit_profile_page.dart';
import 'package:uwearis/features/pages/settings/reference_photos_page.dart';
import 'package:uwearis/features/widgets/common/app_tool_bar.dart';
import 'package:uwearis/features/widgets/common/buttons/pill_button.dart';
import 'package:uwearis/features/widgets/common/cards/generated_image_card.dart';
import 'package:uwearis/features/widgets/common/fields/number_stepper.dart';
import 'package:uwearis/l10n/generated/app_localizations.dart';
import 'package:uwearis/l10n/generated/app_localizations_en.dart';

import '../../helpers/fake_auth.dart';
import '../../helpers/mock_http.dart';
import '../../helpers/text_scale_harness.dart';
import '../../helpers/widget_harness.dart';

final _l10n = AppLocalizationsEn();

class _FakeProfileNotifier extends ProfileNotifier {
  _FakeProfileNotifier({ProfileData? data}) : data = data ?? complete;

  /// Both reference photos, no base model yet.
  static const complete = ProfileData(
    profile: UserProfile(name: 'Test User'),
    bodyRefUrl: 'https://example.com/body.jpg',
    faceRefUrl: 'https://example.com/face.jpg',
  );

  static const empty = ProfileData(profile: UserProfile(name: 'Test User'));

  final ProfileData data;

  @override
  Future<ProfileData> build() async => data;

  /// The backend still has [data].
  @override
  Future<ProfileData?> reloadQuietly() async => data;
}

/// Serves [before]; a refresh serves [after], the backend's state by then.
class _ReloadingProfileNotifier extends ProfileNotifier {
  _ReloadingProfileNotifier({required this.before, required this.after});

  final ProfileData before;
  final ProfileData after;

  @override
  Future<ProfileData> build() async => before;

  @override
  Future<ProfileData?> reloadQuietly() async {
    state = AsyncData(after);
    return after;
  }
}

/// Inputs version unknown, and the re-read fails.
class _UnreadableInputsProfileNotifier extends ProfileNotifier {
  @override
  Future<ProfileData> build() async => const ProfileData(
    profile: UserProfile(name: 'Test User'),
    bodyRefUrl: 'https://example.com/body.jpg',
  );

  @override
  Future<ProfileData?> reloadQuietly() async => null;
}

class _FailingProfileNotifier extends ProfileNotifier {
  @override
  Future<ProfileData> build() async => throw Exception('boom');
}

final _generatePill = find.ancestor(
  of: find.text(_l10n.virtualModelGenerateFreeAction),
  matching: find.byType(PillButton),
);

final _editPhotosPill = find.byKey(const ValueKey('editPhotosAction'));

void _useTallSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

class _FakePointsNotifier extends PointsNotifier {
  _FakePointsNotifier(this.summary);

  final PointsSummary summary;

  @override
  Future<PointsSummary> build() async => summary;
}

PointsSummary _points({required int balance, int cost = 20}) => PointsSummary(
  balance: balance,
  cap: 30000,
  dailyGrant: 0,
  claimedToday: false,
  nextClaimAt: DateTime(2026, 12, 1),
  costs: {'base_model': cost},
);

Future<void> _pumpPage(
  WidgetTester tester, {
  ProfileNotifier? notifier,
  GenerateBaseModel? generate,
  PointsSummary? points,
  Future<void> Function()? forgetPending,
}) {
  return pumpApp(
    tester,
    const MyOutfitProfilePage(),
    overrides: [
      profileProvider.overrideWith(() => notifier ?? _FakeProfileNotifier()),
      if (points != null)
        pointsProvider.overrideWith(() => _FakePointsNotifier(points)),
      generateBaseModelProvider.overrideWithValue(
        generate ?? (_, _) async => fail('generate must not be called'),
      ),
      forgetPendingBaseModelProvider.overrideWithValue(
        forgetPending ?? () async {},
      ),
    ],
    retry: (_, _) => null,
  );
}

/// Records PATCH /users/me bodies; [patchStatus] other than 200 fails them.
http.Client _profileClient(
  List<Map<String, dynamic>> patches, {
  int patchStatus = 200,
}) => MockClient((request) async {
  if (request.method == 'PATCH') {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    patches.add(body);
    return patchStatus == 200
        ? jsonResponse(envelope({'name': 'Test User', ...body}))
        : jsonResponse(envelope(null), status: patchStatus);
  }
  return jsonResponse(envelope({'name': 'Test User'}));
});

void main() {
  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
  });

  group('virtual model', () {
    testWidgets(
      'no photos and no model: the body-photo hint sits above an enabled '
      'Add that opens the reference photos page, no Edit, and temperature '
      'still works',
      (tester) async {
        _useTallSurface(tester);
        final patches = <Map<String, dynamic>>[];
        await http.runWithClient(() async {
          await _pumpPage(
            tester,
            notifier: _FakeProfileNotifier(data: _FakeProfileNotifier.empty),
          );
          await tester.pumpAndSettle();

          expect(
            find.text(_l10n.virtualModelGenerateRequiresBodyRefHint),
            findsOneWidget,
          );
          expect(_generatePill, findsNothing);
          expect(_editPhotosPill, findsNothing);
          final hint = tester.getRect(
            find.text(_l10n.virtualModelGenerateRequiresBodyRefHint),
          );
          final add = find.ancestor(
            of: find.text(_l10n.add),
            matching: find.byType(PillButton),
          );
          expect(tester.widget<PillButton>(add).enabled, isTrue);
          final preview = tester.getRect(find.byType(GeneratedImageCard));
          expect(hint.center.dx, closeTo(preview.center.dx, 1));
          expect(tester.getCenter(add).dx, closeTo(preview.center.dx, 1));
          expect(hint.bottom, lessThan(tester.getRect(add).top));

          await tester.tap(find.byIcon(Icons.add_circle_outline));
          await tester.pumpAndSettle();
          expect(find.text('+1°C'), findsOneWidget);

          await tester.tap(add);
          await tester.pumpAndSettle();
          expect(find.byType(ReferencePhotosPage), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(ReferencePhotosPage),
              matching: find.text(_l10n.addVirtualModelTitle),
            ),
            findsOneWidget,
          );
        }, () => _profileClient(patches));
        expect(patches, [
          {'temperature_offset_c': 1},
        ]);
      },
    );

    testWidgets('Edit opens the reference photos page, and a photo '
        'committed there is what this page shows on return', (tester) async {
      _useTallSurface(tester);
      await _pumpPage(tester);
      await tester.pumpAndSettle();

      await tester.tap(_editPhotosPill);
      await tester.pumpAndSettle();
      expect(find.byType(ReferencePhotosPage), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AppToolBar),
          matching: find.text(_l10n.editVirtualModelTitle),
        ),
        findsOneWidget,
      );

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReferencePhotosPage)),
      );
      container
          .read(profileProvider.notifier)
          .setBodyRefUrl('https://example.com/body-new.jpg', null);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(MyOutfitProfilePage), findsOneWidget);
      expect(find.byType(ReferencePhotosPage), findsNothing);
      expect(
        container.read(profileProvider).value!.bodyRefUrl,
        'https://example.com/body-new.jpg',
      );
      expect(tester.widget<PillButton>(_generatePill).enabled, isTrue);
    });

    testWidgets('a failed profile load shows a retryable error in the model '
        "section only; temperature can't be changed without the saved value", (
      tester,
    ) async {
      _useTallSurface(tester);
      await _pumpPage(tester, notifier: _FailingProfileNotifier());
      await tester.pumpAndSettle();

      expect(find.text(_l10n.failedToLoad), findsOneWidget);
      expect(_editPhotosPill, findsNothing);
      expect(find.text(_l10n.temperatureAdjustmentTitle), findsOneWidget);
      final stepper = tester.widget<NumberStepper>(find.byType(NumberStepper));
      expect(stepper.onIncrement, isNull);
      expect(stepper.onDecrement, isNull);
    });

    testWidgets(
      'Generate confirms first, then calls generateBaseModel, commits its '
      'URL with no success dialog — without touching the temperature',
      (tester) async {
        _useTallSurface(tester);
        var calls = 0;
        final patches = <Map<String, dynamic>>[];
        await http.runWithClient(() async {
          await _pumpPage(
            tester,
            // '' not a real URL: a real fetch needs a sqflite factory the
            // harness lacks.
            generate: (_, _) async {
              calls++;
              return const GeneratedBaseModel(image: UploadedImage(url: ''));
            },
          );
          await tester.pumpAndSettle();

          await tester.tap(_generatePill);
          await tester.pumpAndSettle();
          expect(
            find.text(_l10n.virtualModelGenerateConfirmTitle),
            findsOneWidget,
          );
          expect(calls, 0);

          await tester.tap(
            find.text(_l10n.virtualModelGenerateFreeAction).last,
          );
          await tester.pumpAndSettle();

          expect(calls, 1);
          // Success is silent: no "Done" dialog, the new image is shown.
          expect(find.byType(Dialog), findsNothing);
          final container = ProviderScope.containerOf(
            tester.element(find.byType(MyOutfitProfilePage)),
          );
          expect(container.read(profileProvider).value!.baseModelUrl, '');
        }, () => _profileClient(patches));
        expect(patches, isEmpty);
      },
    );

    testWidgets('a failed generation shows an error dialog', (tester) async {
      _useTallSurface(tester);
      await _pumpPage(
        tester,
        generate: (_, _) async => throw Exception('boom'),
      );
      await tester.pumpAndSettle();

      await tester.tap(_generatePill);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
      await tester.pumpAndSettle();

      expect(find.text(_l10n.virtualModelGenerateFailed), findsOneWidget);
    });

    for (final landed in [true, false]) {
      testWidgets('an unknown outcome re-reads the profile and '
          '${landed ? 'drops' : 'keeps'} the kept key when the model '
          '${landed ? 'changed' : 'is the same'}', (tester) async {
        _useTallSurface(tester);
        ProfileData withModel(String key) => ProfileData(
          profile: const UserProfile(name: 'Test User'),
          bodyRefUrl: 'https://example.com/body.jpg',
          baseModelCacheKey: key,
          baseModelInputsVersion: 'inputs-1',
        );
        var forgotten = 0;
        await _pumpPage(
          tester,
          notifier: _ReloadingProfileNotifier(
            before: withModel('model-1'),
            after: withModel(landed ? 'model-2' : 'model-1'),
          ),
          generate: (_, _) async => throw const BaseModelOutcomeUnknown(),
          forgetPending: () async => forgotten++,
        );
        await tester.pumpAndSettle();

        await tester.tap(_generatePill);
        await tester.pumpAndSettle();
        await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
        await tester.pumpAndSettle();

        expect(
          find.text(_l10n.virtualModelGenerateOutcomeUnknown),
          findsOneWidget,
        );
        expect(forgotten, landed ? 1 : 0);
      });
    }

    testWidgets('an unknown inputs version that can\'t be re-read stops '
        'with an error, keeps the page, and sends nothing', (tester) async {
      _useTallSurface(tester);
      await _pumpPage(tester, notifier: _UnreadableInputsProfileNotifier());
      await tester.pumpAndSettle();

      await tester.tap(_generatePill);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
      await tester.pumpAndSettle();

      expect(find.text(_l10n.virtualModelGenerateFailed), findsOneWidget);
      expect(_generatePill, findsOneWidget);
    });

    testWidgets('each successful generation bumps the image cache key, so a '
        "regenerate can't keep showing the stale cached bytes", (tester) async {
      _useTallSurface(tester);
      var calls = 0;
      await _pumpPage(
        tester,
        generate: (_, _) async {
          calls++;
          return const GeneratedBaseModel(image: UploadedImage(url: ''));
        },
      );
      await tester.pumpAndSettle();

      String cacheKeyOf() => tester
          .widget<GeneratedImageCard>(find.byType(GeneratedImageCard))
          .cacheKey!;
      final before = cacheKeyOf();

      await tester.tap(_generatePill);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(cacheKeyOf(), isNot(before));
    });

    testWidgets(
      'an expired base model URL re-signs through getBaseModel and syncs the '
      'fresh URL back with compare-and-set',
      (tester) async {
        _useTallSurface(tester);
        const original = 'https://example.com/base-model.jpg';
        var refreshCalls = 0;
        await pumpApp(
          tester,
          const MyOutfitProfilePage(),
          overrides: [
            profileProvider.overrideWith(
              () => _FakeProfileNotifier(
                data: _FakeProfileNotifier.complete.copyWith(
                  baseModelUrl: original,
                ),
              ),
            ),
            fetchFreshBaseModelUrlProvider.overrideWithValue(() async {
              refreshCalls++;
              return 'https://example.com/base-model-fresh.jpg';
            }),
          ],
        );
        await tester.pump();

        GeneratedImageCard card() =>
            tester.widget<GeneratedImageCard>(find.byType(GeneratedImageCard));
        final container = ProviderScope.containerOf(
          tester.element(find.byType(MyOutfitProfilePage)),
        );

        final fresh = await card().onRefreshUrl!();
        expect(refreshCalls, 1);

        card().onUrlRefreshed!(original, fresh!);
        await tester.pump();
        expect(container.read(profileProvider).value!.baseModelUrl, fresh);
        expect(card().imageUrl, fresh);

        // A late refresh of the old URL must not revert the newer one.
        card().onUrlRefreshed!(original, 'https://example.com/stale.jpg');
        await tester.pump();
        expect(container.read(profileProvider).value!.baseModelUrl, fresh);
      },
    );
  });

  group('temperature adjustment', () {
    testWidgets("shows the account's saved offset", (tester) async {
      _useTallSurface(tester);
      await _pumpPage(
        tester,
        notifier: _FakeProfileNotifier(
          data: const ProfileData(
            profile: UserProfile(name: 'Test User', temperatureOffsetC: -2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(_l10n.temperatureAdjustmentTitle), findsOneWidget);
      expect(find.text('-2°C'), findsOneWidget);
      expect(find.text(_l10n.temperatureAdjustmentWarmer), findsOneWidget);
      expect(find.text(_l10n.temperatureAdjustmentLighter), findsOneWidget);
    });

    testWidgets('stepping PATCHes only temperature_offset_c and keeps the '
        'saved value for the next visit', (tester) async {
      _useTallSurface(tester);
      final patches = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await _pumpPage(tester);
        await tester.pumpAndSettle();
        expect(find.text('0°C'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.add_circle_outline));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.add_circle_outline));
        await tester.pumpAndSettle();
        expect(find.text('+2°C'), findsOneWidget);
      }, () => _profileClient(patches));

      expect(patches, isNotEmpty);
      for (final body in patches) {
        expect(body.keys, ['temperature_offset_c']);
      }
      expect(patches.last, {'temperature_offset_c': 2});
      // Not cached on the device: the account's profile holds it.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('temperature_offset'), isNull);

      // Re-entering reads the saved value back.
      final page = tester.element(find.byType(MyOutfitProfilePage));
      unawaited(
        Navigator.of(page).pushReplacement(
          MaterialPageRoute(builder: (_) => const MyOutfitProfilePage()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+2°C'), findsOneWidget);
    });

    testWidgets('a failed save offers Retry and leaves the cache untouched, '
        'and leaving asks before discarding it', (tester) async {
      _useTallSurface(tester);
      final patches = <Map<String, dynamic>>[];
      await http.runWithClient(() async {
        await pumpApp(
          tester,
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const MyOutfitProfilePage(),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
          overrides: [
            profileProvider.overrideWith(() => _FakeProfileNotifier()),
          ],
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.add_circle_outline));
        await tester.pumpAndSettle();
        expect(find.text(_l10n.retry), findsOneWidget);
        await tester.tap(find.byKey(AppDialog.dismissButtonKey));
        await tester.pumpAndSettle();
        expect(find.text('+1°C'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text(_l10n.unsavedChangesTitle), findsOneWidget);
        await tester.tap(find.text(_l10n.dontSave));
        await tester.pumpAndSettle();
        expect(find.byType(MyOutfitProfilePage), findsNothing);
      }, () => _profileClient(patches, patchStatus: 500));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('temperature_offset'), isNull);
    });

    testWidgets('+ is disabled at the +5°C upper bound', (tester) async {
      _useTallSurface(tester);
      await _pumpPage(
        tester,
        notifier: _FakeProfileNotifier(
          data: const ProfileData(
            profile: UserProfile(name: 'Test User', temperatureOffsetC: 5),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+5°C'), findsOneWidget);
      final stepper = tester.widget<NumberStepper>(find.byType(NumberStepper));
      expect(stepper.onIncrement, isNull);
      expect(stepper.onDecrement, isNotNull);
    });
  });

  group('free generation used', () {
    final cooling = _FakeProfileNotifier.complete.copyWith(
      baseModelFreeAvailable: false,
    );
    final pointsPill = find.ancestor(
      of: find.text(_l10n.virtualModelGeneratePointsAction(20)),
      matching: find.byType(PillButton),
    );

    testWidgets('after the free generation the pill offers points; '
        'confirming generates with points', (tester) async {
      _useTallSurface(tester);
      final modes = <BaseModelGenerationMode>[];
      await _pumpPage(
        tester,
        notifier: _FakeProfileNotifier(data: cooling),
        points: _points(balance: 50),
        generate: (mode, _) async {
          modes.add(mode);
          return const GeneratedBaseModel(image: UploadedImage(url: ''));
        },
      );
      await tester.pumpAndSettle();

      expect(_generatePill, findsNothing);
      expect(pointsPill, findsOneWidget);

      await tester.tap(pointsPill);
      await tester.pumpAndSettle();
      expect(
        find.text(_l10n.virtualModelGeneratePointsConfirmTitle(20)),
        findsOneWidget,
      );
      expect(modes, isEmpty);

      await tester.tap(
        find.text(_l10n.virtualModelGeneratePointsAction(20)).last,
      );
      await tester.pumpAndSettle();
      expect(modes, [BaseModelGenerationMode.points]);
    });

    testWidgets('without enough points it explains and never generates', (
      tester,
    ) async {
      _useTallSurface(tester);
      await _pumpPage(
        tester,
        notifier: _FakeProfileNotifier(data: cooling),
        points: _points(balance: 10),
      );
      await tester.pumpAndSettle();

      await tester.tap(pointsPill);
      await tester.pumpAndSettle();
      expect(
        find.text(_l10n.virtualModelGenerateNotEnoughPointsTitle),
        findsOneWidget,
      );
      expect(
        find.text(_l10n.virtualModelGeneratePointsConfirmTitle(20)),
        findsNothing,
      );
    });

    testWidgets('a price of 0 reads as free and needs no balance', (
      tester,
    ) async {
      _useTallSurface(tester);
      final modes = <BaseModelGenerationMode>[];
      await _pumpPage(
        tester,
        notifier: _FakeProfileNotifier(data: cooling),
        points: _points(balance: 0, cost: 0),
        generate: (mode, _) async {
          modes.add(mode);
          return const GeneratedBaseModel(image: UploadedImage(url: ''));
        },
      );
      await tester.pumpAndSettle();

      final freePill = find.ancestor(
        of: find.text(_l10n.virtualModelGenerateFreeAction),
        matching: find.byType(PillButton),
      );
      await tester.tap(freePill);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(_l10n.virtualModelGenerateFreeNowConfirmBody),
        findsOneWidget,
      );
      expect(
        find.text(_l10n.virtualModelGenerateNotEnoughPointsTitle),
        findsNothing,
      );
      await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
      await tester.pumpAndSettle();
      expect(modes, [BaseModelGenerationMode.points]);
    });

    testWidgets('a free generation refused as already used (on another '
        'device) shows why', (tester) async {
      _useTallSurface(tester);
      await http.runWithClient(() async {
        await _pumpPage(
          tester,
          generate: (_, _) async => throw const ApiException(
            statusCode: 409,
            errorCode: baseModelFreeUsedErrorCode,
            message: 'free generation used',
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(_generatePill);
        await tester.pumpAndSettle();
        await tester.tap(find.text(_l10n.virtualModelGenerateFreeAction).last);
        await tester.pumpAndSettle();

        expect(find.text(_l10n.virtualModelFreeUsedError), findsOneWidget);
      }, () => _profileClient([]));
    });
  });

  group('ensureVirtualModelReady', () {
    Future<List<bool>> pumpGate(WidgetTester tester, ProfileData data) async {
      final results = <bool>[];
      await pumpApp(
        tester,
        Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () async =>
                results.add(await ensureVirtualModelReady(context, ref)),
            child: const Text('create outfit'),
          ),
        ),
        overrides: [
          profileProvider.overrideWith(() => _FakeProfileNotifier(data: data)),
        ],
      );
      await tester.tap(find.text('create outfit'));
      await tester.pumpAndSettle();
      return results;
    }

    testWidgets('lets the flow go on once a base model exists', (tester) async {
      final results = await pumpGate(
        tester,
        _FakeProfileNotifier.complete.copyWith(
          baseModelUrl: 'https://example.com/model.jpg',
        ),
      );
      expect(results, [true]);
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('without a base model it stops the flow and offers to set '
        'one up in My Outfit Profile', (tester) async {
      _useTallSurface(tester);
      final results = await pumpGate(tester, _FakeProfileNotifier.complete);
      expect(find.text(_l10n.virtualModelRequiredTitle), findsOneWidget);

      await tester.tap(find.text(_l10n.virtualModelRequiredAction));
      await tester.pumpAndSettle();
      expect(results, [false]);
      expect(find.byType(MyOutfitProfilePage), findsOneWidget);
    });
  });

  group('layout', () {
    setUpAll(loadAppFont);

    for (final c in layoutCases) {
      for (final withModel in [false, true]) {
        testWidgets('${describeCase(c)} · ${withModel ? 'model' : 'no model'}: '
            'nothing overflows or truncates', (tester) async {
          applyLayoutCase(tester, c, height: 2400);
          await pumpApp(
            tester,
            const MyOutfitProfilePage(),
            overrides: [
              profileProvider.overrideWith(
                () => _FakeProfileNotifier(
                  data: withModel
                      ? _FakeProfileNotifier.complete.copyWith(
                          baseModelUrl: 'https://example.com/model.jpg',
                        )
                      : _FakeProfileNotifier.complete,
                ),
              ),
            ],
          );
          await tester.pump();
          await tester.pump();

          final l10n = AppLocalizations.of(
            tester.element(find.byType(MyOutfitProfilePage)),
          );
          final page = find.byType(MyOutfitProfilePage);
          for (final text in [
            l10n.virtualModelSectionTitle,
            l10n.edit,
            l10n.virtualModelSectionSubtitle,
            l10n.temperatureAdjustmentTitle,
            l10n.temperatureAdjustmentDescription,
            l10n.temperatureAdjustmentWarmer,
            l10n.temperatureAdjustmentLighter,
          ]) {
            final f = find.text(text);
            expect(f, findsOneWidget, reason: text);
            expectWithin(tester, f, page);
          }
          for (final text in [
            l10n.virtualModelSectionSubtitle,
            l10n.temperatureAdjustmentDescription,
            l10n.temperatureAdjustmentWarmer,
            l10n.temperatureAdjustmentLighter,
          ]) {
            expectNoBrokenWords(tester, find.text(text));
          }
          // Warmer belongs to −, Lighter to +, beside or under each.
          final minus = tester.getCenter(
            find.byIcon(Icons.remove_circle_outline),
          );
          final plus = tester.getCenter(find.byIcon(Icons.add_circle_outline));
          final warmer = tester.getCenter(
            find.text(l10n.temperatureAdjustmentWarmer),
          );
          final lighter = tester.getCenter(
            find.text(l10n.temperatureAdjustmentLighter),
          );
          expect(warmer.dx, lessThan(plus.dx));
          expect(lighter.dx, greaterThan(minus.dx));
          expect(warmer.dx, lessThan(lighter.dx));
          if (c.width == 390 && c.scale == 1.0) {
            expect(warmer.dx, lessThan(minus.dx));
            expect(lighter.dx, greaterThan(plus.dx));
            expect(warmer.dy, closeTo(minus.dy, 2));
          }
          expect(isTruncated(tester, find.text(l10n.edit)), false);
          // Edit sits on the card title's line, above the subtitle.
          final edit = tester.getRect(_editPhotosPill);
          final title = tester.getRect(
            find.text(l10n.virtualModelSectionTitle),
          );
          final subtitle = tester.getRect(
            find.text(l10n.virtualModelSectionSubtitle),
          );
          expectWithin(tester, _editPhotosPill, page);
          expect(edit.left, greaterThan(title.right));
          expect(title.center.dy, inInclusiveRange(edit.top, edit.bottom));
          expect(edit.overlaps(title), isFalse);
          expect(subtitle.top - title.bottom, greaterThanOrEqualTo(10 - 0.01));
          if (withModel) {
            final card = tester.getRect(find.byType(GeneratedImageCard));
            expect(card.height, closeTo(card.width * 4 / 3, 1));
          }
        });
      }
    }
  });
}
