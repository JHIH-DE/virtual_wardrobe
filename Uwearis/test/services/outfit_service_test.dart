import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/outfit_service.dart';
import 'package:uwearis/data/outfit.dart';
import 'package:uwearis/data/outfit_group.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/outfit';

http.Response _jsonResponse(Object? body, {int status = 200}) {
  return http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );
}

Map<String, dynamic> _envelope(Object? data) => {
  'success': true,
  'message': 'ok',
  'data': data,
  'error_code': null,
};

/// A minimal, valid OutfitOut JSON map, overridable per test.
Map<String, dynamic> _outfitJson({
  int outfitId = 1,
  int groupId = 1,
  String groupType = 'general',
}) => {
  'outfit_id': outfitId,
  'group_id': groupId,
  'group_type': groupType,
  'status': 'completed',
  'name': null,
  'garment_ids': [1, 2],
  'result_image_url': 'https://example.com/$outfitId.jpg',
  'season': <String>[],
  'style': <String>[],
  'is_favorite': false,
};

void main() {
  setUp(setUpFakeAuth);

  group('createGroup', () {
    test('POSTs {type} and returns the new group_id', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'group_id': 12,
            'type': 'general',
            'name': null,
            'cover_outfit_id': null,
          }),
        );
      });

      final groupId = await http.runWithClient(
        () => OutfitService().createGroup(),
        () => client,
      );

      expect(groupId, 12);
      expect(captured.method, 'POST');
      expect(captured.url.toString(), _base);
      expect(jsonDecode(captured.body), {'type': 'general'});
    });

    test('throws when the response is missing group_id', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({})),
      );

      await expectLater(
        http.runWithClient(() => OutfitService().createGroup(), () => client),
        throwsA(isA<Exception>()),
      );
    });

    // A JSON encoder can emit an integer id as a float.
    test('accepts a group_id returned as a float', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({'group_id': 12.0})),
      );

      final groupId = await http.runWithClient(
        () => OutfitService().createGroup(),
        () => client,
      );

      expect(groupId, 12);
    });
  });

  group('getAllOutfitGroups → outfitGroupCovers', () {
    test('builds the query string from type/size/sort, from page 1', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'items': [],
            'total': 0,
            'page': 1,
            'size': 20,
            'sort': 'created_at_desc',
          }),
        );
      });

      await http.runWithClient(
        () =>
            _allOutfitCovers(type: 'general', size: 30, sort: 'created_at_asc'),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.queryParameters, {
        'type': 'general',
        'page': '1',
        'size': '30',
        'sort': 'created_at_asc',
      });
    });

    test(
      'picks the cover outfit as the representative, not the lowest id',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse(
            _envelope({
              'items': [
                {
                  'group_id': 40,
                  'name': 'Weekend Look',
                  'cover_outfit_id': 66,
                  'outfits': [
                    _outfitJson(outfitId: 65, groupId: 40),
                    _outfitJson(outfitId: 66, groupId: 40),
                  ],
                },
              ],
            }),
          ),
        );

        final outfits = await http.runWithClient(
          () => _allOutfitCovers(),
          () => client,
        );

        expect(outfits, hasLength(1));
        final rep = outfits.single;
        expect(rep.id, 66, reason: 'should show the cover, not the lowest id');
      },
    );

    test(
      'falls back to the lowest outfit_id when cover_outfit_id is null',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse(
            _envelope({
              'items': [
                {
                  'group_id': 40,
                  'name': null,
                  'cover_outfit_id': null,
                  'outfits': [
                    _outfitJson(outfitId: 70, groupId: 40),
                    _outfitJson(outfitId: 65, groupId: 40),
                  ],
                },
              ],
            }),
          ),
        );

        final outfits = await http.runWithClient(
          () => _allOutfitCovers(),
          () => client,
        );

        expect(outfits.single.id, 65);
      },
    );

    test('falls back to the lowest outfit_id when cover_outfit_id names no '
        'outfit in the group', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'items': [
              {
                'group_id': 40,
                'name': null,
                'cover_outfit_id': 99,
                'outfits': [
                  _outfitJson(outfitId: 70, groupId: 40),
                  _outfitJson(outfitId: 65, groupId: 40),
                  _outfitJson(outfitId: 68, groupId: 40),
                ],
              },
            ],
          }),
        ),
      );

      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => client,
      );

      expect(outfits.single.id, 65);
      // The group's own value is still carried, even though it matched
      // no version.
    });

    test('skips a group whose outfits list is empty', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'items': [
              {'group_id': 1, 'cover_outfit_id': null, 'outfits': []},
            ],
          }),
        ),
      );

      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => client,
      );
      expect(outfits, isEmpty);
    });
  });

  group('getAllOutfitGroups pagination', () {
    /// [count] groups, newest (highest group_id) first — the backend's
    /// `created_at_desc` order. Each holds one outfit with id = group id.
    List<Map<String, dynamic>> groupsNewestFirst(int count) => [
      for (var id = count; id >= 1; id--)
        {
          'group_id': id,
          'name': null,
          'cover_outfit_id': null,
          'outfits': [_outfitJson(outfitId: id, groupId: id)],
        },
    ];

    /// Serves [groups] by `page`/`size` like the backend's offset pagination.
    /// [total] overrides the reported `total` (the field is omitted when it
    /// returns [_omit]).
    MockClient pagedBackend(
      List<Map<String, dynamic>> groups, {
      required List<http.Request> requests,
      Object? Function(int page)? total,
      http.Response? Function(int page)? override,
    }) {
      return MockClient((request) async {
        requests.add(request);
        final page = int.parse(request.url.queryParameters['page']!);
        final size = int.parse(request.url.queryParameters['size']!);
        final replaced = override?.call(page);
        if (replaced != null) return replaced;
        final start = (page - 1) * size;
        final items = start >= groups.length
            ? const <Map<String, dynamic>>[]
            : groups.sublist(start, (start + size).clamp(0, groups.length));
        final reported = total == null ? groups.length : total(page);
        return _jsonResponse(
          _envelope({
            'items': items,
            if (!identical(reported, _omit)) 'total': reported,
            'page': page,
            'size': size,
            'sort': 'created_at_desc',
          }),
        );
      });
    }

    for (final (count, expectedRequests) in [
      (0, 1),
      (1, 1),
      (99, 1),
      (100, 1),
      (101, 2),
      (200, 2),
      (201, 3),
    ]) {
      test('$count groups: all of them, in backend order, in '
          '$expectedRequests request(s)', () async {
        final requests = <http.Request>[];
        final outfits = await http.runWithClient(
          () => _allOutfitCovers(sort: 'created_at_desc'),
          () => pagedBackend(groupsNewestFirst(count), requests: requests),
        );

        expect(outfits.map((o) => o.groupId), [
          for (var id = count; id >= 1; id--) id,
        ]);
        expect(requests, hasLength(expectedRequests));
        for (final (i, r) in requests.indexed) {
          expect(r.url.queryParameters, {
            'type': 'general',
            'page': '${i + 1}',
            'size': '100',
            'sort': 'created_at_desc',
          });
        }
      });
    }

    for (final (label, reported) in [
      ('missing', _omit),
      ('null', null),
      ('not a number', 'many'),
      ('negative', -1),
    ]) {
      test('a $label total: stops at the first short page', () async {
        final requests = <http.Request>[];
        final outfits = await http.runWithClient(
          () => _allOutfitCovers(),
          () => pagedBackend(
            groupsNewestFirst(150),
            requests: requests,
            total: (_) => reported,
          ),
        );

        expect(outfits, hasLength(150));
        expect(requests, hasLength(2));
      });
    }

    test('a missing total on an exact multiple: stops at the empty page '
        'after it', () async {
      final requests = <http.Request>[];
      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => pagedBackend(
          groupsNewestFirst(200),
          requests: requests,
          total: (_) => _omit,
        ),
      );

      expect(outfits, hasLength(200));
      expect(requests, hasLength(3));
    });

    test('a total larger than what exists: stops at the short page', () async {
      final requests = <http.Request>[];
      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => pagedBackend(
          groupsNewestFirst(150),
          requests: requests,
          total: (_) => 500,
        ),
      );

      expect(outfits, hasLength(150));
      expect(requests, hasLength(2));
    });

    test('a backend that ignores `page` (same full page every time) '
        "doesn't loop forever or duplicate groups", () async {
      final requests = <http.Request>[];
      final firstPage = groupsNewestFirst(250).sublist(0, 100);
      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => pagedBackend(
          groupsNewestFirst(250),
          requests: requests,
          total: (_) => _omit,
          override: (_) => _jsonResponse(_envelope({'items': firstPage})),
        ),
      );

      expect(outfits, hasLength(100));
      expect(outfits.map((o) => o.groupId).toSet(), hasLength(100));
      expect(requests, hasLength(2));
    });

    test('a group created mid-walk shifts the pages: the group repeated on '
        'the next page appears once, in its first position', () async {
      final requests = <http.Request>[];
      final groups = groupsNewestFirst(150);
      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => pagedBackend(
          groups,
          requests: requests,
          override: (page) {
            if (page != 2) return null;
            // A new group pushed everything down one: page 2 now starts
            // with page 1's last group.
            return _jsonResponse(
              _envelope({'items': groups.sublist(99, 150), 'total': 151}),
            );
          },
        ),
      );

      expect(outfits.map((o) => o.groupId), [
        for (var id = 150; id >= 1; id--) id,
      ]);
    });

    test('empty groups count toward paging but are not returned', () async {
      final groups = groupsNewestFirst(120);
      for (final g in groups.take(10)) {
        g['outfits'] = <Object?>[];
      }
      final requests = <http.Request>[];
      final outfits = await http.runWithClient(
        () => _allOutfitCovers(),
        () => pagedBackend(groups, requests: requests),
      );

      expect(outfits, hasLength(110));
      expect(requests, hasLength(2));
    });

    test('a backend that never stops sending new full pages hits the '
        'backstop and fails — not a silently truncated list', () {
      final requests = <http.Request>[];
      expect(
        http.runWithClient(
          () => _allOutfitCovers(),
          () => pagedBackend(
            groupsNewestFirst(10100),
            requests: requests,
            total: (_) => _omit,
          ),
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('a failed later page fails the whole call — no partial list', () {
      final requests = <http.Request>[];
      expect(
        http.runWithClient(
          () => _allOutfitCovers(),
          () => pagedBackend(
            groupsNewestFirst(150),
            requests: requests,
            override: (page) => page == 2
                ? _jsonResponse({
                    'success': false,
                    'message': 'boom',
                    'data': null,
                    'error_code': 'INTERNAL_SERVER_ERROR',
                  }, status: 500)
                : null,
          ),
        ),
        throwsA(isA<ApiException>()),
      );
    });

    test('a malformed later page fails the whole call', () {
      final requests = <http.Request>[];
      expect(
        http.runWithClient(
          () => _allOutfitCovers(),
          () => pagedBackend(
            groupsNewestFirst(150),
            requests: requests,
            override: (page) =>
                page == 2 ? _jsonResponse(_envelope({'total': 150})) : null,
          ),
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('getOutfitGroup versions', () {
    test('reads the group cover_outfit_id and name', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'group_id': 12,
            'type': 'general',
            'name': 'My Weekend Fit',
            'cover_outfit_id': 101,
            'outfits': [
              _outfitJson(outfitId: 101, groupId: 12),
              _outfitJson(outfitId: 102, groupId: 12),
            ],
          }),
        ),
      );

      final group = await http.runWithClient(
        () => OutfitService().getOutfitGroup(12),
        () => client,
      );

      expect(group.versions, hasLength(2));
      expect(group.coverOutfitId, 101);
      expect(group.name, 'My Weekend Fit');
    });

    // OutfitService is a singleton with a per-group cache, so each test uses
    // its own group id.
    test('a second call is served from the cache, not the network', () async {
      var requests = 0;
      final client = MockClient((request) async {
        requests++;
        return _jsonResponse(
          _envelope({
            'group_id': 501,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 501)],
          }),
        );
      });

      await http.runWithClient(() async {
        final first = await _groupVersions(501);
        final second = await _groupVersions(501);
        expect(second, same(first));
      }, () => client);

      expect(requests, 1);
    });

    test(
      "re-fetches once a cached outfit's image URL is a stale signed URL",
      () async {
        var requests = 0;
        final client = MockClient((request) async {
          requests++;
          final imageUrl = requests == 1
              // Expired: signed in 2020, 60s validity.
              ? 'https://img.example/1.jpg'
                    '?X-Goog-Date=20200101T000000Z&X-Goog-Expires=60'
              : 'https://img.example/1-fresh.jpg';
          return _jsonResponse(
            _envelope({
              'group_id': 502,
              'name': null,
              'cover_outfit_id': null,
              'outfits': [
                {
                  ..._outfitJson(outfitId: 1, groupId: 502),
                  'result_image_url': imageUrl,
                },
              ],
            }),
          );
        });

        await http.runWithClient(() async {
          await _groupVersions(502);
          final second = await _groupVersions(502);
          expect(second.single.imageUrl, 'https://img.example/1-fresh.jpg');
        }, () => client);

        expect(requests, 2);
      },
    );

    test(
      'clearGroupCache drops every cached group, forcing a re-fetch — the '
      'session-boundary cleanup this depends on (see clearSignedInSession)',
      () async {
        var requests = 0;
        final client = MockClient((request) async {
          requests++;
          return _jsonResponse(
            _envelope({
              'group_id': 503,
              'name': null,
              'cover_outfit_id': null,
              'outfits': [_outfitJson(outfitId: 1, groupId: 503)],
            }),
          );
        });

        await http.runWithClient(() async {
          await _groupVersions(503);
          OutfitService().clearGroupCache();
          await _groupVersions(503);
        }, () => client);

        expect(requests, 2);
      },
    );
  });

  group('mutations invalidate the cached getOutfitGroup result', () {
    test('generateOutfit (adding a version to an existing group)', () async {
      var groupOutfitsRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/generate')) {
          return _jsonResponse(
            _envelope(_outfitJson(outfitId: 2, groupId: 601)),
          );
        }
        groupOutfitsRequests++;
        return _jsonResponse(
          _envelope({
            'group_id': 601,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 601)],
          }),
        );
      });

      await http.runWithClient(() async {
        await _groupVersions(601);
        await OutfitService().generateOutfit(garmentIds: [1], groupId: 601);
        await _groupVersions(601);
      }, () => client);

      expect(groupOutfitsRequests, 2);
    });

    test('regenerateOutfit', () async {
      var groupOutfitsRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/regenerate')) {
          return _jsonResponse(
            _envelope(_outfitJson(outfitId: 1, groupId: 602)),
          );
        }
        groupOutfitsRequests++;
        return _jsonResponse(
          _envelope({
            'group_id': 602,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 602)],
          }),
        );
      });

      await http.runWithClient(() async {
        await _groupVersions(602);
        await OutfitService().regenerateOutfit(602, 1);
        await _groupVersions(602);
      }, () => client);

      expect(groupOutfitsRequests, 2);
    });

    test('updateOutfit', () async {
      var groupOutfitsRequests = 0;
      final client = MockClient((request) async {
        if (request.method == 'PATCH') {
          return _jsonResponse(
            _envelope(_outfitJson(outfitId: 1, groupId: 604)),
          );
        }
        groupOutfitsRequests++;
        return _jsonResponse(
          _envelope({
            'group_id': 604,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 604)],
          }),
        );
      });

      await http.runWithClient(() async {
        await _groupVersions(604);
        await OutfitService().updateOutfit(604, 1, name: 'Renamed');
        await _groupVersions(604);
      }, () => client);

      expect(groupOutfitsRequests, 2);
    });

    test('deleteOutfit', () async {
      var groupOutfitsRequests = 0;
      final client = MockClient((request) async {
        if (request.method == 'DELETE') {
          return _jsonResponse(_envelope(null));
        }
        groupOutfitsRequests++;
        return _jsonResponse(
          _envelope({
            'group_id': 605,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 605)],
          }),
        );
      });

      await http.runWithClient(() async {
        await _groupVersions(605);
        await OutfitService().deleteOutfit(605, 1);
        await _groupVersions(605);
      }, () => client);

      expect(groupOutfitsRequests, 2);
    });

    test(
      'updateGroup (name/cover_outfit_id are overlaid onto every outfit)',
      () async {
        var groupOutfitsRequests = 0;
        final client = MockClient((request) async {
          if (request.method == 'PATCH') {
            return _jsonResponse(_envelope({}));
          }
          groupOutfitsRequests++;
          return _jsonResponse(
            _envelope({
              'group_id': 606,
              'name': null,
              'cover_outfit_id': null,
              'outfits': [_outfitJson(outfitId: 1, groupId: 606)],
            }),
          );
        });

        await http.runWithClient(() async {
          await _groupVersions(606);
          await OutfitService().updateGroup(606, name: 'Renamed');
          await _groupVersions(606);
        }, () => client);

        expect(groupOutfitsRequests, 2);
      },
    );

    test('deleteGroup', () async {
      var groupOutfitsRequests = 0;
      final client = MockClient((request) async {
        if (request.method == 'DELETE') {
          return _jsonResponse(_envelope(null));
        }
        groupOutfitsRequests++;
        return _jsonResponse(
          _envelope({
            'group_id': 607,
            'name': null,
            'cover_outfit_id': null,
            'outfits': [_outfitJson(outfitId: 1, groupId: 607)],
          }),
        );
      });

      await http.runWithClient(() async {
        await _groupVersions(607);
        await OutfitService().deleteGroup(607);
        // Re-hitting the mocked endpoint proves the cache entry was evicted.
        await _groupVersions(607);
      }, () => client);

      expect(groupOutfitsRequests, 2);
    });
  });

  group('generateOutfit', () {
    test(
      'creates a group first when groupId is omitted, then generates into it',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/generate')) {
            return _jsonResponse(
              _envelope(_outfitJson(outfitId: 5, groupId: 9)),
            );
          }
          return _jsonResponse(
            _envelope({
              'group_id': 9,
              'type': 'general',
              'name': null,
              'cover_outfit_id': null,
            }),
          );
        });

        final outfit = await http.runWithClient(
          () => OutfitService().generateOutfit(garmentIds: [1, 2, 3]),
          () => client,
        );

        expect(outfit.id, 5);
        expect(requests, hasLength(2), reason: 'createGroup then generate');
        expect(requests[0].url.toString(), _base);
        expect(requests[1].url.toString(), '$_base/9/generate');
        final payload = jsonDecode(requests[1].body) as Map<String, dynamic>;
        expect(payload['garment_ids'], [1, 2, 3]);
        expect(payload['is_favorite'], false);
        expect(payload.containsKey('background_id'), isFalse);
        expect(payload.containsKey('garment_adjustments'), isFalse);
      },
    );

    test(
      'sends garment_adjustments, skipping garments with no picks',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(_envelope(_outfitJson()));
        });

        await http.runWithClient(
          () => OutfitService().generateOutfit(
            garmentIds: [132, 127],
            groupId: 7,
            adjustments: {
              132: {'zipper': 1},
              127: {},
            },
          ),
          () => client,
        );

        final payload = jsonDecode(captured.body) as Map<String, dynamic>;
        expect(payload['garment_adjustments'], [
          {
            'garment_id': 132,
            'adjustments': {'zipper': 1},
          },
        ]);
      },
    );

    test(
      'createManualOutfit sends garment_adjustments only when set',
      () async {
        final bodies = <Map<String, dynamic>>[];
        final client = MockClient((request) async {
          bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return _jsonResponse(_envelope(_outfitJson()));
        });

        await http.runWithClient(() async {
          await OutfitService().createManualOutfit(garmentIds: [1], groupId: 7);
          await OutfitService().createManualOutfit(
            garmentIds: [106],
            groupId: 7,
            adjustments: {
              106: {'shirt_buttons': 1},
            },
          );
        }, () => client);

        expect(bodies[0].containsKey('garment_adjustments'), isFalse);
        expect(bodies[1]['garment_adjustments'], [
          {
            'garment_id': 106,
            'adjustments': {'shirt_buttons': 1},
          },
        ]);
      },
    );

    test(
      'reuses an existing groupId and omits background_id when null',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(_envelope(_outfitJson()));
        });

        await http.runWithClient(
          () => OutfitService().generateOutfit(
            garmentIds: [1],
            groupId: 7,
            backgroundId: 3,
          ),
          () => client,
        );

        expect(captured.url.toString(), '$_base/7/generate');
        final payload = jsonDecode(captured.body) as Map<String, dynamic>;
        expect(payload['background_id'], 3);
      },
    );

    // Throwing TimeoutException from the MockClient stands in for .timeout()
    // firing, without a real wall-clock wait.
    test('surfaces a TimeoutException from a stalled render', () async {
      await expectLater(
        http.runWithClient(
          () => OutfitService().generateOutfit(garmentIds: [1], groupId: 7),
          () => MockClient((request) async {
            throw TimeoutException('simulated slow render');
          }),
        ),
        throwsA(isA<TimeoutException>()),
      );
    });
  });

  group('getAdjustmentOptions', () {
    test('parses the table, keeping non-contiguous codes', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope([
            {
              'key': 'zipper',
              'label': '外套拉鍊',
              'default_code': 3,
              'options': [
                {'code': 1, 'label': '全拉'},
                {'code': 3.0, 'label': '敞開'},
              ],
            },
            {
              'key': 'laces',
              'label': '鞋帶',
              'default_code': null,
              'options': [
                {'code': 1, 'label': '正常'},
                {'code': 'bad', 'label': 'dropped'},
              ],
            },
          ]),
        );
      });

      final defs = await http.runWithClient(
        () => OutfitService().getAdjustmentOptions(),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.toString(), '$_base/adjustment-options');
      expect(defs.map((d) => d.key), ['zipper', 'laces']);
      expect(defs[0].label, '外套拉鍊');
      expect(defs[0].options.map((o) => o.code), [1, 3]);
      expect(defs[1].options.map((o) => o.label), ['正常']);
    });
  });

  group('regenerateOutfit', () {
    test(
      'POSTs to the regenerate endpoint, omitting background_id when null',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(_envelope(_outfitJson(outfitId: 5, groupId: 9)));
        });

        final outfit = await http.runWithClient(
          () => OutfitService().regenerateOutfit(9, 5),
          () => client,
        );

        expect(outfit.id, 5);
        expect(captured.url.toString(), '$_base/9/5/regenerate');
        expect(jsonDecode(captured.body), {});
      },
    );
  });

  group('updateOutfit', () {
    test('only sends the fields that were actually passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_outfitJson()));
      });

      await http.runWithClient(
        () => OutfitService().updateOutfit(1, 1, name: 'Renamed'),
        () => client,
      );

      expect(captured.method, 'PATCH');
      expect(jsonDecode(captured.body), {'name': 'Renamed'});
    });

    test('sends multiple fields together when multiple are passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_outfitJson()));
      });

      await http.runWithClient(
        () => OutfitService().updateOutfit(
          1,
          1,
          name: 'New Name',
          style: ['minimal'],
          season: ['summer'],
        ),
        () => client,
      );

      expect(jsonDecode(captured.body), {
        'name': 'New Name',
        'style': ['minimal'],
        'season': ['summer'],
      });
    });
  });

  group('updateGroup', () {
    test('sends only name when coverOutfitId is omitted', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => OutfitService().updateGroup(12, name: 'Weekend Look'),
        () => client,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.toString(), '$_base/12');
      expect(jsonDecode(captured.body), {'name': 'Weekend Look'});
    });

    test('sends cover_outfit_id when set, without touching name', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => OutfitService().updateGroup(12, coverOutfitId: 101),
        () => client,
      );

      expect(jsonDecode(captured.body), {'cover_outfit_id': 101});
    });

    test('sends an empty body when nothing is passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => OutfitService().updateGroup(12),
        () => client,
      );

      expect(jsonDecode(captured.body), {});
    });
  });

  group('deleteOutfit / deleteGroup', () {
    test('deleteOutfit sends DELETE to the outfit path', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(
        () => OutfitService().deleteOutfit(9, 5),
        () => client,
      );

      expect(captured.method, 'DELETE');
      expect(captured.url.toString(), '$_base/9/5');
    });

    test('deleteGroup sends DELETE to the group path', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(
        () => OutfitService().deleteGroup(9),
        () => client,
      );

      expect(captured.method, 'DELETE');
      expect(captured.url.toString(), '$_base/9');
    });
  });

  group('getOutfitsByGarments', () {
    test('POSTs garment_ids and returns the flat outfit list', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope([
            _outfitJson(outfitId: 101, groupId: 12, groupType: 'general'),
            _outfitJson(outfitId: 214, groupId: 40, groupType: 'trip'),
          ]),
        );
      });

      final outfits = await http.runWithClient(
        () => OutfitService().getOutfitsByGarments([12, 55]),
        () => client,
      );

      expect(captured.url.toString(), '$_base/by-garments');
      expect(jsonDecode(captured.body), {
        'garment_ids': [12, 55],
      });
      expect(outfits, hasLength(2));
      expect(outfits[1].groupType, OutfitGroupType.trip);
    });
  });

  group('error handling', () {
    test('a non-2xx response throws, surfacing the status code', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null), status: 404),
      );

      await expectLater(
        http.runWithClient(
          () => OutfitService().getOutfit(1, 999),
          () => client,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('404'),
          ),
        ),
      );
    });

    test('a 401 with no stored refresh token throws AuthExpiredException '
        'without attempting a refresh call', () async {
      // No refresh_token key at all: getRefreshToken() must return null (not
      // '') to hit _doRefresh's early throw before POST /auth/refresh.
      FlutterSecureStorage.setMockInitialValues({
        'access_token': 'fake-access-token',
      });
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return _jsonResponse(_envelope(null), status: 401);
      });

      await expectLater(
        http.runWithClient(() => OutfitService().getOutfit(1, 1), () => client),
        throwsA(isA<AuthExpiredException>()),
      );
      expect(
        requestCount,
        1,
        reason: 'should not attempt POST /auth/refresh with no stored token',
      );
    });
  });

  group('getAllOutfitGroups', () {
    test('keeps every version of each group and drops empty groups', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'items': [
              {
                'group_id': 901,
                'name': 'Weekend Look',
                'cover_outfit_id': 912,
                'outfits': [
                  _outfitJson(outfitId: 911, groupId: 901),
                  _outfitJson(outfitId: 912, groupId: 901),
                ],
              },
              {'group_id': 902, 'outfits': <Object>[]},
            ],
          }),
        ),
      );

      final groups = await http.runWithClient(
        () => OutfitService().getAllOutfitGroups(),
        () => client,
      );

      expect(groups.map((g) => g.groupId), [901]);
      final g = groups.single;
      expect(g.versions.map((o) => o.id), [911, 912]);
      expect(g.name, 'Weekend Look');
      expect(g.cover!.id, 912);
    });
  });

  group('getOutfitGroup', () {
    test('returns the group and serves the next call from the cache', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return _jsonResponse(
          _envelope({
            'group_id': 903,
            'name': 'Office',
            'cover_outfit_id': null,
            'outfits': [
              _outfitJson(outfitId: 931, groupId: 903),
              _outfitJson(outfitId: 932, groupId: 903),
            ],
          }),
        );
      });

      final OutfitGroup first = await http.runWithClient(
        () => OutfitService().getOutfitGroup(903),
        () => client,
      );
      final second = await http.runWithClient(
        () => OutfitService().getOutfitGroup(903),
        () => client,
      );

      expect(calls, 1);
      expect(second, same(first));
      expect(first.name, 'Office');
      expect(first.versions.map((o) => o.id), [931, 932]);
      expect(first.cover!.id, 931);
    });
  });

  group('moveOutfits', () {
    Map<String, dynamic> groupJson(int groupId, List<int> outfitIds) => {
      'group_id': groupId,
      'type': 'general',
      'name': 'G$groupId',
      'cover_outfit_id': null,
      'outfits': [
        for (final id in outfitIds) _outfitJson(outfitId: id, groupId: groupId),
      ],
    };

    test(
      'POSTs outfit_ids to the target and refreshes both groups\' cache',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.path.endsWith('/move')) {
            return _jsonResponse(_envelope(groupJson(702, [9, 1])));
          }
          return _jsonResponse(_envelope(groupJson(701, [1, 2])));
        });
        final linkChanges = <void>[];
        final sub = OutfitService.garmentLinkChanges.listen(linkChanges.add);
        addTearDown(sub.cancel);

        late OutfitGroup moved;
        await http.runWithClient(() async {
          await _groupVersions(701);
          moved = await OutfitService().moveOutfits(702, outfitIds: [1]);
          // Served from the reply, not fetched.
          await _groupVersions(702);
          // The source's cached copy still listed the moved version.
          await _groupVersions(701);
        }, () => client);
        await Future<void>.delayed(Duration.zero);

        final move = requests.singleWhere((r) => r.url.path.endsWith('/move'));
        expect(move.method, 'POST');
        expect(move.url.toString(), '$_base/702/move');
        expect(jsonDecode(move.body), {
          'outfit_ids': [1],
          'delete_empty_sources': true,
        });
        expect(moved.groupId, 702);
        expect(moved.versions.map((o) => o.id), [9, 1]);
        expect(requests.where((r) => r.method == 'GET').length, 2);
        expect(linkChanges, hasLength(1));
      },
    );

    test('a new group is named, then the move is sent; a refused move '
        'deletes the group', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'PATCH') return _jsonResponse(_envelope({}));
        if (request.method == 'POST' && request.url.path.endsWith('/move')) {
          return _jsonResponse({
            'success': false,
            'message': 'nope',
            'data': null,
            'error_code': 'SOURCE_GROUP_NOT_GENERAL',
          }, status: 400);
        }
        if (request.method == 'POST') {
          return _jsonResponse(_envelope({'group_id': 703}));
        }
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(() async {
        await expectLater(
          OutfitService().moveOutfitsToNewGroup([1], name: 'Weekend'),
          throwsA(isA<ApiException>()),
        );
        await Future<void>.delayed(Duration.zero);
      }, () => client);

      expect(
        requests.map((r) => '${r.method} ${r.url.path.split('/outfit').last}'),
        ['POST ', 'PATCH /703', 'POST /703/move', 'DELETE /703'],
      );
      expect(jsonDecode(requests[1].body), {'name': 'Weekend'});
    });

    test(
      'a failed rename deletes the still-empty group and moves nothing',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.method == 'PATCH') {
            throw http.ClientException('connection closed');
          }
          if (request.method == 'POST') {
            return _jsonResponse(_envelope({'group_id': 705}));
          }
          return _jsonResponse(_envelope(null));
        });

        await http.runWithClient(() async {
          await expectLater(
            OutfitService().moveOutfitsToNewGroup([1], name: 'Weekend'),
            throwsA(isA<http.ClientException>()),
          );
          await Future<void>.delayed(Duration.zero);
        }, () => client);

        expect(
          requests.map(
            (r) => '${r.method} ${r.url.path.split('/outfit').last}',
          ),
          ['POST ', 'PATCH /705', 'DELETE /705'],
        );
      },
    );

    Future<List<String>> newGroupRequests(
      Future<http.Response> Function() onMove, {
      Future<void> Function()? onPatch,
    }) async {
      final requests = <String>[];
      final client = MockClient((request) async {
        requests.add(
          '${request.method} ${request.url.path.split('/outfit').last}',
        );
        if (request.url.path.endsWith('/move')) return onMove();
        if (request.method == 'PATCH') {
          await onPatch?.call();
          return _jsonResponse(_envelope({}));
        }
        if (request.method == 'POST') {
          return _jsonResponse(_envelope({'group_id': 706}));
        }
        return _jsonResponse(_envelope(null));
      });
      await http.runWithClient(() async {
        try {
          await OutfitService().moveOutfitsToNewGroup([1], name: 'Weekend');
        } catch (_) {}
        await Future<void>.delayed(Duration.zero);
      }, () => client);
      return requests;
    }

    test(
      'a gateway 5xx keeps the new group: the move may have landed',
      () async {
        final requests = await newGroupRequests(
          () async => http.Response('<html>Bad Gateway</html>', 504),
        );
        expect(requests, isNot(contains('DELETE /706')));
      },
    );

    test(
      "the backend's own 5xx (with an error_code) deletes the new group",
      () async {
        final requests = await newGroupRequests(
          () async => _jsonResponse({
            'success': false,
            'message': 'x',
            'data': null,
            'error_code': 'INTERNAL_ERROR',
          }, status: 500),
        );
        expect(requests.last, 'DELETE /706');
      },
    );

    test(
      'a session ending before the move sends nothing more for it',
      () async {
        final requests = await newGroupRequests(
          () async => _jsonResponse(_envelope(null)),
          onPatch: AuthStorage.clear,
        );
        expect(requests, ['POST ', 'PATCH /706']);
      },
    );

    test('a lost reply keeps the new group: the outfit may be in it', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/move')) {
          throw http.ClientException('connection closed');
        }
        if (request.method == 'PATCH') return _jsonResponse(_envelope({}));
        return _jsonResponse(_envelope({'group_id': 704}));
      });

      await http.runWithClient(() async {
        await expectLater(
          OutfitService().moveOutfitsToNewGroup([1], name: 'Weekend'),
          throwsA(isA<http.ClientException>()),
        );
        await Future<void>.delayed(Duration.zero);
      }, () => client);

      expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
    });
  });

  group('copyTripOutfit', () {
    const copyUrl =
        '${AppConfig.baseUrl}${AppConfig.apiPath}'
        '/trip_plans/7/outfits/3/copy-to-outfits';

    test(
      'POSTs the target with the key and caches the returned group',
      () async {
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          return _jsonResponse(
            _envelope({
              'group_id': 702,
              'type': 'general',
              'name': 'Office',
              'cover_outfit_id': null,
              'outfits': [
                _outfitJson(outfitId: 9, groupId: 702),
                _outfitJson(outfitId: 10, groupId: 702),
              ],
              'created_outfit_id': 10,
            }),
            status: 201,
          );
        });
        final linkChanges = <void>[];
        final sub = OutfitService.garmentLinkChanges.listen(linkChanges.add);
        addTearDown(sub.cancel);

        late TripOutfitCopy copy;
        await http.runWithClient(() async {
          copy = await OutfitService().copyTripOutfit(
            7,
            tripOutfitId: 3,
            targetGroupId: 702,
            idempotencyKey: 'key-1',
          );
          // Served from the reply, not fetched.
          await _groupVersions(702);
        }, () => client);
        await Future<void>.delayed(Duration.zero);

        final post = requests.single;
        expect(post.method, 'POST');
        expect(post.url.toString(), copyUrl);
        expect(post.headers['Idempotency-Key'], 'key-1');
        expect(jsonDecode(post.body), {'target_group_id': 702});
        expect(copy.group.groupId, 702);
        expect(copy.group.versions.map((o) => o.id), [9, 10]);
        expect(copy.createdOutfitId, 10);
        expect(linkChanges, hasLength(1));
      },
    );

    test('a new group sends a null target', () async {
      late http.Request post;
      final client = MockClient((request) async {
        post = request;
        return _jsonResponse(
          _envelope({
            'group_id': 705,
            'type': 'general',
            'name': 'Airport Layers',
            'outfits': [_outfitJson(outfitId: 11, groupId: 705)],
            'created_outfit_id': 11,
          }),
          status: 201,
        );
      });

      final copy = await http.runWithClient(
        () => OutfitService().copyTripOutfit(
          7,
          tripOutfitId: 3,
          targetGroupId: null,
          idempotencyKey: 'key-2',
        ),
        () => client,
      );

      expect(jsonDecode(post.body), {'target_group_id': null});
      expect(copy.group.groupId, 705);
      expect(copy.createdOutfitId, 11);
    });

    test('an unreadable 201 is an unknown outcome, not a refusal', () async {
      final client = MockClient(
        (_) async => _jsonResponse(_envelope({'group_id': 705}), status: 201),
      );

      final error = await http.runWithClient(
        () => OutfitService()
            .copyTripOutfit(
              7,
              tripOutfitId: 3,
              targetGroupId: null,
              idempotencyKey: 'key-4',
            )
            .then<Object?>((_) => null, onError: (Object e) => e),
        () => client,
      );

      expect(error, isA<ApiException>());
      expect(OutfitService.isRequestRefused(error! as ApiException), isFalse);
    });

    test('isRequestRefused: only a 4xx or a business-coded 5xx', () {
      ApiException e(int status, [String? code]) =>
          ApiException(statusCode: status, errorCode: code, message: '');
      expect(OutfitService.isRequestRefused(e(201)), isFalse);
      expect(OutfitService.isRequestRefused(e(404)), isTrue);
      expect(OutfitService.isRequestRefused(e(502)), isFalse);
      expect(OutfitService.isRequestRefused(e(500, 'X')), isTrue);
      expect(
        OutfitService.isRequestRefused(e(500, 'INTERNAL_SERVER_ERROR')),
        isFalse,
        reason: 'the catch-all may follow the commit',
      );
    });

    test('a pending key is reused only for the same target and content, '
        'until forgotten or too old', () {
      final service = OutfitService()..clearPendingTripCopyKeys();
      var clock = DateTime(2026, 12, 20, 10);
      service.now = () => clock;
      addTearDown(() {
        service.now = DateTime.now;
        service.clearPendingTripCopyKeys();
      });
      String key(int? target, [String content = '1-2|5|/a.jpg']) =>
          service.tripCopyKey(
            7,
            tripOutfitId: 3,
            targetGroupId: target,
            content: content,
          );

      final first = key(null);
      expect(key(null), first);
      expect(key(702), isNot(first));
      expect(key(null, '1-3|5|/a.jpg'), isNot(first), reason: 'edited');

      clock = clock.add(const Duration(minutes: 29));
      expect(key(null), first);
      clock = clock.add(const Duration(minutes: 2));
      final renewed = key(null);
      expect(renewed, isNot(first), reason: 'older than 30 min');

      service.forgetTripCopyKey(
        7,
        tripOutfitId: 3,
        targetGroupId: null,
        content: '1-2|5|/a.jpg',
      );
      expect(key(null), isNot(renewed));
    });

    test('a refusal surfaces its error code', () async {
      final client = MockClient(
        (_) async => _jsonResponse({
          'success': false,
          'message': 'nope',
          'data': null,
          'error_code': 'TRIP_OUTFIT_GARMENTS_DELETED',
        }, status: 400),
      );

      await http.runWithClient(
        () => expectLater(
          OutfitService().copyTripOutfit(
            7,
            tripOutfitId: 3,
            targetGroupId: null,
            idempotencyKey: 'key-3',
          ),
          throwsA(
            isA<ApiException>().having(
              (e) => e.errorCode,
              'errorCode',
              'TRIP_OUTFIT_GARMENTS_DELETED',
            ),
          ),
        ),
        () => client,
      );
    });
  });
}

/// A group's versions as the pages hold them.
Future<List<Outfit>> _groupVersions(
  int groupId, {
  bool forceRefresh = false,
}) async => (await OutfitService().getOutfitGroup(
  groupId,
  forceRefresh: forceRefresh,
)).versions;

/// What the Outfits list shows: one representative per group.
Future<List<Outfit>> _allOutfitCovers({
  String type = 'general',
  int size = 100,
  String? sort,
}) async => outfitGroupCovers(
  await OutfitService().getAllOutfitGroups(type: type, size: size, sort: sort),
);

/// Marks a field the fake backend leaves out of its reply.
const Object _omit = Object();
