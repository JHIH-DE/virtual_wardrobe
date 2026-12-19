import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

Map<String, dynamic> _outfit(int id, int groupId, {String imageUrl = ''}) => {
  'outfit_id': id,
  'group_id': groupId,
  'group_type': 'general',
  'status': 'completed',
  'garment_ids': <int>[],
  'result_image_url': imageUrl,
  'season': <String>[],
  'style': <String>[],
  'is_favorite': false,
};

/// A group holding a single outfit.
Map<String, dynamic> _group(int outfitId, int groupId, {String? name}) => {
  'group_id': groupId,
  'name': name,
  'cover_outfit_id': null,
  'outfits': [_outfit(outfitId, groupId)],
};

/// A group of several versions, the first one its cover.
Map<String, dynamic> _multiGroup(int groupId, List<int> outfitIds) => {
  'group_id': groupId,
  'name': null,
  'cover_outfit_id': outfitIds.first,
  'outfits': [for (final id in outfitIds) _outfit(id, groupId)],
};

Future<void> withOutfits(
  List<Map<String, dynamic>> groups,
  Future<void> Function(ProviderContainer container) body, {
  Future<http.Response> Function(http.Request request)? onRequest,
}) {
  final client = MockClient(
    onRequest ?? (_) async => jsonResponse(envelope({'items': groups})),
  );
  return http.runWithClient(() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(outfitsProvider.future);
    await body(container);
  }, () => client);
}

void main() {
  setUp(setUpFakeAuth);

  group('groups', () {
    List<int> versionIds(ProviderContainer c, int groupId) => c
        .read(outfitsProvider)
        .value!
        .firstWhere((g) => g.groupId == groupId)
        .versions
        .map((o) => o.id)
        .toList();

    test('build() keeps every version of each group', () {
      return withOutfits(
        [
          _multiGroup(10, [1, 2, 3]),
        ],
        (c) async {
          expect(versionIds(c, 10), [1, 2, 3]);
          final cover = outfitGroupCovers(
            c.read(outfitsProvider).value!,
          ).single;
          expect(cover.id, 1);
        },
      );
    });

    test('removeOutfitVersion keeps the group while versions remain', () {
      return withOutfits(
        [
          _multiGroup(10, [1, 2]),
          _group(3, 20),
        ],
        (c) async {
          final outfits = c.read(outfitsProvider.notifier);
          outfits.removeOutfitVersion(1);
          expect(versionIds(c, 10), [2]);
          // The cover is gone, so the next version stands for the group.
          expect(outfitGroupCovers(c.read(outfitsProvider).value!).first.id, 2);

          outfits.removeOutfitVersion(3);
          expect(c.read(outfitsProvider).value!.map((g) => g.groupId), [10]);
        },
      );
    });

    test('moveOutfitVersion moves a version into an existing group', () {
      return withOutfits(
        [
          _multiGroup(10, [1, 2]),
          _group(3, 20),
        ],
        (c) async {
          final target = OutfitGroup.fromJson(_multiGroup(20, [3, 1]));
          c.read(outfitsProvider.notifier).moveOutfitVersion(1, target);
          expect(versionIds(c, 10), [2]);
          expect(versionIds(c, 20), [3, 1]);
          // The moved cover's group falls back to what is left.
          expect(outfitGroupCovers(c.read(outfitsProvider).value!).first.id, 2);
        },
      );
    });

    test('moveOutfitVersion drops an emptied source and adds a new group '
        'first', () {
      return withOutfits([_group(1, 10), _group(2, 20)], (c) async {
        final outfits = c.read(outfitsProvider.notifier);
        final target = OutfitGroup.fromJson(_group(1, 30));
        outfits.moveOutfitVersion(1, target);
        // Idempotent: the guard replays edits onto a later fetch.
        outfits.moveOutfitVersion(1, target);
        expect(c.read(outfitsProvider).value!.map((g) => g.groupId), [30, 20]);
      });
    });

    test('a non-cover version takes tag edits', () {
      return withOutfits(
        [
          _multiGroup(10, [1, 2]),
        ],
        (c) async {
          final outfits = c.read(outfitsProvider.notifier);
          outfits.updateOutfitTags(
            2,
            style: const ['minimal'],
            suitableTemperature: (
              minC: 15,
              maxC: 21,
              source: OutfitTemperatureSource.manual,
            ),
          );
          final second = c.read(outfitsProvider).value!.single.versions.last;
          expect(second.style, ['minimal']);
          expect(second.suitableTempMinC, 15);
          final first = c.read(outfitsProvider).value!.single.versions.first;
          expect(first.style, isNot(['minimal']));
        },
      );
    });
  });

  test('build() flattens groups to their representative outfits', () {
    return withOutfits([_group(1, 10), _group(2, 20)], (c) async {
      expect(
        outfitGroupCovers(c.read(outfitsProvider).value!).map((o) => o.id),
        [1, 2],
      );
    });
  });

  group('optimistic mutations', () {
    test('removeGroup drops the matching group', () {
      return withOutfits([_group(1, 10), _group(2, 20)], (c) async {
        c.read(outfitsProvider.notifier).removeGroup(10);
        expect(
          outfitGroupCovers(c.read(outfitsProvider).value!).map((o) => o.id),
          [2],
        );
      });
    });

    test('updateGroupName matches by groupId, not outfit id', () {
      return withOutfits([_group(1, 10), _group(2, 20)], (c) async {
        c
            .read(outfitsProvider.notifier)
            .updateGroupName(20, name: 'Weekend Look');
        final list = c.read(outfitsProvider).value!;
        expect(list.firstWhere((g) => g.groupId == 20).name, 'Weekend Look');
        expect(list.firstWhere((g) => g.groupId == 10).name, isNull);
      });
    });
  });

  group('edits with nothing loaded', () {
    test('after a failed load, an added group re-fetches instead of standing '
        'in for the whole list', () {
      var requests = 0;
      final client = MockClient((_) async {
        requests++;
        if (requests == 1) return jsonResponse({'success': false}, status: 400);
        return jsonResponse(
          envelope({
            'items': [_group(1, 10), _group(2, 20)],
          }),
        );
      });
      return http.runWithClient(() async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final sub = c.listen(outfitsProvider, (_, _) {});
        addTearDown(sub.close);
        await expectLater(c.read(outfitsProvider.future), throwsA(anything));
        expect(c.read(outfitsProvider).hasError, isTrue);

        c
            .read(outfitsProvider.notifier)
            .upsertOutfitGroup(OutfitGroup.fromJson(_group(2, 20)));
        expect(c.read(outfitsProvider).hasValue, isFalse);
        await pumpEventQueue();

        expect(requests, 2);
        expect(c.read(outfitsProvider).value!.map((g) => g.groupId), [10, 20]);
      }, () => client);
    });

    test('during the first load, an edit is replayed onto its reply', () {
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return jsonResponse(
          envelope({
            'items': [_group(1, 10)],
          }),
        );
      });
      return http.runWithClient(() async {
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final future = c.read(outfitsProvider.future);
        c
            .read(outfitsProvider.notifier)
            .upsertOutfitGroup(OutfitGroup.fromJson(_group(2, 20)));
        expect(c.read(outfitsProvider).hasValue, isFalse);
        final groups = await future;
        expect(groups.map((g) => g.groupId), [20, 10]);
      }, () => client);
    });
  });

  group('isStale / refreshIfNeeded', () {
    test(
      'isStale is true when a result image URL is an expired signed URL',
      () {
        final client = MockClient(
          (_) async => jsonResponse(
            envelope({
              'items': [
                {
                  'group_id': 10,
                  'cover_outfit_id': null,
                  'outfits': [_outfit(1, 10, imageUrl: expiredSignedUrl)],
                },
              ],
            }),
          ),
        );
        return http.runWithClient(() async {
          final container = ProviderContainer();
          addTearDown(container.dispose);
          await container.read(outfitsProvider.future);
          expect(container.read(outfitsProvider.notifier).isStale, isTrue);
        }, () => client);
      },
    );

    test('refreshIfNeeded re-fetches an empty list, skips a fresh one', () {
      var requests = 0;
      return withOutfits(
        const [],
        (c) async {
          expect(requests, 1);
          await c.read(outfitsProvider.notifier).refreshIfNeeded();
          expect(requests, 2, reason: 'empty -> refresh');
        },
        onRequest: (_) async {
          requests++;
          return jsonResponse(envelope({'items': const []}));
        },
      );
    });
  });
}
