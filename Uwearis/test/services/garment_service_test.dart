import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/utils/idempotency_key.dart';
import 'package:uwearis/core/services/auth_handler.dart';
import 'package:uwearis/core/services/garment_service.dart';
import 'package:uwearis/data/bag_details.dart';
import 'package:uwearis/data/closet_analysis.dart';
import 'package:uwearis/data/garment.dart';
import 'package:uwearis/data/top_details.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/garments';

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

Map<String, dynamic> _garmentJson(int id, {String imageUrl = ''}) => {
  'id': id,
  'garment_id': id,
  'name': 'Garment $id',
  'category': 'Top',
  'sub_category': 'Tee',
  'upload_url': '',
  'object_name': '',
  'image_url': imageUrl,
};

/// A GCS V4 signed URL that expired in 2020.
const _expiredSignedUrl =
    'https://storage.googleapis.com/x.jpg'
    '?X-Goog-Date=20200101T000000Z&X-Goog-Expires=60';

String _freshSignedUrl() {
  final now = DateTime.now().toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  final stamp =
      '${now.year}${two(now.month)}${two(now.day)}'
      'T${two(now.hour)}${two(now.minute)}${two(now.second)}Z';
  return 'https://storage.googleapis.com/x.jpg'
      '?X-Goog-Date=$stamp&X-Goog-Expires=3600';
}

void main() {
  // GarmentService is a singleton with an in-memory cache, so every test
  // uses its own garment id.
  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
  });

  group('initUpload / completeUpload', () {
    test(
      'initUpload POSTs the content_type and returns upload details',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({
              'upload_url': 'https://up.example.com',
              'object_name': 'g/1.jpg',
            }),
          );
        });

        final result = await http.runWithClient(
          () => GarmentService().initUpload(),
          () => client,
        );

        expect(captured.url.toString(), '$_base/init-upload');
        expect(jsonDecode(captured.body), {'content_type': 'image/jpeg'});
        expect(result.uploadUrl, 'https://up.example.com');
      },
    );

    test(
      'completeUpload sends the garment fields and date-only purchase_date',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(_envelope(_garmentJson(101)));
        });

        final garment = Garment(
          name: 'Navy Blazer',
          category: GarmentCategory.outer,
          subCategory: 'Blazer',
          uploadUrl: '',
          objectName: 'g/101.jpg',
          purchaseDate: DateTime(2025, 3, 14, 9, 30),
        );

        final result = await http.runWithClient(
          () => GarmentService().completeUpload(garment, {'note': 'x'}),
          () => client,
        );

        expect(result.id, 101);
        expect(captured.url.toString(), '$_base/complete');
        final payload = jsonDecode(captured.body) as Map<String, dynamic>;
        expect(payload['name'], 'Navy Blazer');
        expect(payload['category'], 'Outer');
        expect(payload['object_name'], 'g/101.jpg');
        expect(payload['purchase_date'], '2025-03-14');
        expect(payload['metadata'], {'note': 'x'});
        expect(payload.containsKey('style'), isFalse);
        expect(payload.containsKey('analysis_token'), isFalse);
      },
    );

    test('completeUpload sends a picked L3 style at the top level', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(102)));
      });

      await http.runWithClient(
        () => GarmentService().completeUpload(
          const Garment(
            name: 'Overshirt',
            category: GarmentCategory.top,
            subCategory: 'Shirts',
            style: 'Overshirt',
            uploadUrl: '',
            objectName: 'g/102.jpg',
          ),
          {'style': 'Overshirt'},
        ),
        () => client,
      );

      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload['sub_category'], 'Shirts');
      expect(payload['style'], 'Overshirt');
    });

    test('uploadNewGarment hands the analysis token and the assistant draft '
        'to complete', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());
      Map<String, dynamic>? payload;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/init-upload')) {
          return _jsonResponse(
            _envelope({
              'upload_url': 'https://example.com/put',
              'object_name': 'g/103.jpg',
            }),
          );
        }
        if (request.method == 'PUT') return http.Response('', 200);
        payload = jsonDecode(request.body) as Map<String, dynamic>;
        return _jsonResponse(_envelope(_garmentJson(103)));
      });

      await http.runWithClient(
        () => GarmentService().uploadNewGarment(
          tempFile.path,
          analysisToken: 'an-1',
          assistantDraftId: 70,
          describe: (init) => (
            Garment(
              name: 'Tee',
              category: GarmentCategory.top,
              subCategory: 'T-Shirts',
              uploadUrl: init.uploadUrl,
              objectName: init.objectName,
            ),
            <String, dynamic>{},
          ),
        ),
        () => client,
      );

      expect(payload?['object_name'], 'g/103.jpg');
      expect(payload?['analysis_token'], 'an-1');
      expect(payload?['assistant_draft_id'], 70);
    });
  });

  group('getGarments', () {
    Map<String, dynamic> pageEnvelope(
      List<Map<String, dynamic>> items, {
      required int total,
      required int page,
      int size = 100,
    }) =>
        _envelope({'items': items, 'total': total, 'page': page, 'size': size});

    test(
      'GETs page 1 and populates the cache for getGarment to reuse',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            pageEnvelope(
              [_garmentJson(201), _garmentJson(202)],
              total: 2,
              page: 1,
            ),
          );
        });

        final garments = await http.runWithClient(
          () => GarmentService().getGarments(),
          () => client,
        );
        expect(garments, hasLength(2));
        expect(
          captured.url.toString(),
          '$_base?page=1&size=100&include_deleted=true',
        );

        // A throwing client proves getGarment(201) is served from cache.
        final throwingClient = MockClient((request) async {
          throw StateError('should not hit the network for a cached garment');
        });
        final cached = await http.runWithClient(
          () => GarmentService().getGarment(201),
          () => throwingClient,
        );
        expect(cached.name, 'Garment 201');
      },
    );

    test('an empty closet returns an empty list', () async {
      final client = MockClient(
        (request) async =>
            _jsonResponse(pageEnvelope(const [], total: 0, page: 1)),
      );

      final garments = await http.runWithClient(
        () => GarmentService().getGarments(),
        () => client,
      );

      expect(garments, isEmpty);
    });

    test(
      'a missing items list throws instead of crashing on a bad cast',
      () async {
        final client = MockClient(
          (request) async =>
              _jsonResponse(_envelope({'total': 0, 'page': 1, 'size': 100})),
        );

        await expectLater(
          http.runWithClient(
            () => GarmentService().getGarments(),
            () => client,
          ),
          throwsA(
            isA<Exception>().having(
              (e) => e.toString(),
              'message',
              contains('getGarments'),
            ),
          ),
        );
      },
    );

    test('walks every page until it has all items', () async {
      // Pages of 100, 100, then a partial 50 (total 250).
      final requestedPages = <int>[];
      final client = MockClient((request) async {
        final page = int.parse(request.url.queryParameters['page']!);
        requestedPages.add(page);
        final count = page < 3 ? 100 : 50;
        final start = (page - 1) * 100;
        final items = List.generate(
          count,
          (i) => _garmentJson(900000 + start + i),
        );
        return _jsonResponse(pageEnvelope(items, total: 250, page: page));
      });

      final garments = await http.runWithClient(
        () => GarmentService().getGarments(),
        () => client,
      );

      expect(garments, hasLength(250));
      expect(requestedPages, [1, 2, 3]);
    });
  });

  group('getGarment caching', () {
    test('fetches over the network on a cold cache', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return _jsonResponse(_envelope(_garmentJson(301)));
      });

      final garment = await http.runWithClient(
        () => GarmentService().getGarment(301),
        () => client,
      );

      expect(garment.id, 301);
      expect(requestCount, 1);
    });

    test(
      're-fetches when the cached image URL is a stale signed URL',
      () async {
        var requestCount = 0;
        final client = MockClient((request) async {
          requestCount++;
          // First response has an expired signed URL, the second a fresh one.
          return _jsonResponse(
            _envelope(
              _garmentJson(
                302,
                imageUrl: requestCount == 1
                    ? _expiredSignedUrl
                    : _freshSignedUrl(),
              ),
            ),
          );
        });

        await http.runWithClient(
          () => GarmentService().getGarment(302),
          () => client,
        );
        expect(requestCount, 1);

        // Expired signed URL -> must hit the network again.
        await http.runWithClient(
          () => GarmentService().getGarment(302),
          () => client,
        );
        expect(requestCount, 2);

        // Fresh URL -> served from cache.
        final throwingClient = MockClient((request) async {
          throw StateError(
            'should not hit the network for a fresh cache entry',
          );
        });
        await http.runWithClient(
          () => GarmentService().getGarment(302),
          () => throwingClient,
        );
      },
    );

    test('includeDeleted adds include_deleted=true to the request', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(303)));
      });

      await http.runWithClient(
        () => GarmentService().getGarment(303, includeDeleted: true),
        () => client,
      );

      expect(captured.url.toString(), '$_base/303?include_deleted=true');
    });

    test('omits include_deleted entirely by default', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(304)));
      });

      await http.runWithClient(
        () => GarmentService().getGarment(304),
        () => client,
      );

      expect(captured.url.toString(), '$_base/304');
    });

    test('clearGarmentCache drops every cached garment, forcing a re-fetch — '
        'the session-boundary cleanup this depends on (see '
        'clearSignedInSession)', () async {
      var requestCount = 0;
      final client = MockClient((request) async {
        requestCount++;
        return _jsonResponse(_envelope(_garmentJson(305)));
      });

      await http.runWithClient(() async {
        await GarmentService().getGarment(305);
        GarmentService().clearGarmentCache();
        await GarmentService().getGarment(305);
      }, () => client);

      expect(requestCount, 2);
    });
  });

  group('restoreGarment', () {
    test(
      'PATCHes {is_deleted: false} and caches the restored garment',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({..._garmentJson(401), 'is_deleted': false}),
          );
        });

        final restored = await http.runWithClient(
          () => GarmentService().restoreGarment(401),
          () => client,
        );

        expect(captured.method, 'PATCH');
        expect(captured.url.toString(), '$_base/401');
        expect(jsonDecode(captured.body), {'is_deleted': false});
        expect(restored.isDeleted, isFalse);

        // A throwing client proves this is served from cache.
        final cached = await http.runWithClient(
          () => GarmentService().getGarment(401),
          () => MockClient((request) async {
            throw StateError('should not hit the network for a cached garment');
          }),
        );
        expect(cached.isDeleted, isFalse);
      },
    );

    test('a non-2xx response throws and leaves the cache untouched', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null), status: 404),
      );

      await expectLater(
        http.runWithClient(
          () => GarmentService().restoreGarment(402),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('setHidden', () {
    test('PATCHes only is_hidden and caches the reply', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({..._garmentJson(411), 'is_hidden': true}),
        );
      });

      final updated = await http.runWithClient(
        () => GarmentService().setHidden(411, isHidden: true),
        () => client,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.toString(), '$_base/411');
      expect(jsonDecode(captured.body), {'is_hidden': true});
      expect(updated.isHidden, isTrue);

      final cached = await http.runWithClient(
        () => GarmentService().getGarment(411),
        () => MockClient((request) async {
          throw StateError('should not hit the network for a cached garment');
        }),
      );
      expect(cached.isHidden, isTrue);
    });

    test('a non-2xx response throws', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null), status: 500),
      );

      await expectLater(
        http.runWithClient(
          () => GarmentService().setHidden(412, isHidden: true),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('deleteGarment', () {
    test('treats 200/204/404 all as success', () async {
      for (final status in [200, 204, 404]) {
        final id = 400 + status;
        final client = MockClient((request) async => http.Response('', status));
        await http.runWithClient(
          () => GarmentService().deleteGarment(id),
          () => client,
        );
      }
    });

    test('throws for any other status code', () async {
      final client = MockClient((request) async => http.Response('', 500));
      await expectLater(
        http.runWithClient(
          () => GarmentService().deleteGarment(500),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('a 500 throws a plain Exception, not AuthExpiredException', () async {
      final client = MockClient((request) async => http.Response('', 500));
      await expectLater(
        http.runWithClient(
          () => GarmentService().deleteGarment(511),
          () => client,
        ),
        throwsA(allOf(isA<Exception>(), isNot(isA<AuthExpiredException>()))),
      );
    });

    test('recovers when the first 401 is cleared by a token refresh', () async {
      var deleteAttempts = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          return _jsonResponse(
            _envelope({
              'access_token': 'new-access',
              'refresh_token': 'new-refresh',
            }),
          );
        }
        deleteAttempts++;
        return http.Response('', deleteAttempts == 1 ? 401 : 200);
      });

      await http.runWithClient(
        () => GarmentService().deleteGarment(601),
        () => client,
      );

      expect(deleteAttempts, 2);
    });

    // The page relies on this to show the session-expired flow rather than
    // the generic "delete failed" error.
    test(
      'throws AuthExpiredException when the retry after refresh still 401s',
      () async {
        final client = MockClient((request) async {
          if (request.url.path.endsWith('/auth/refresh')) {
            return _jsonResponse(
              _envelope({
                'access_token': 'new-access',
                'refresh_token': 'new-refresh',
              }),
            );
          }
          return http.Response('', 401);
        });

        await expectLater(
          http.runWithClient(
            () => GarmentService().deleteGarment(602),
            () => client,
          ),
          throwsA(isA<AuthExpiredException>()),
        );
      },
    );

    test('a successful delete evicts the garment from the cache', () async {
      await http.runWithClient(
        () => GarmentService().getGarment(604),
        () => MockClient(
          (request) async => _jsonResponse(_envelope(_garmentJson(604))),
        ),
      );

      await http.runWithClient(
        () => GarmentService().deleteGarment(604),
        () => MockClient((request) async => http.Response('', 200)),
      );

      var refetched = 0;
      await http.runWithClient(
        () => GarmentService().getGarment(604),
        () => MockClient((request) async {
          refetched++;
          return _jsonResponse(_envelope(_garmentJson(604)));
        }),
      );
      expect(refetched, 1);
    });

    test('a 404 is an idempotent success and still evicts the cache', () async {
      await http.runWithClient(
        () => GarmentService().getGarment(606),
        () => MockClient(
          (request) async => _jsonResponse(_envelope(_garmentJson(606))),
        ),
      );

      await http.runWithClient(
        () => GarmentService().deleteGarment(606),
        () => MockClient((request) async => http.Response('', 404)),
      );

      var refetched = 0;
      await http.runWithClient(
        () => GarmentService().getGarment(606),
        () => MockClient((request) async {
          refetched++;
          return _jsonResponse(_envelope(_garmentJson(606)));
        }),
      );
      expect(refetched, 1);
    });

    test('a failed delete leaves the cache entry intact', () async {
      await http.runWithClient(
        () => GarmentService().getGarment(605),
        () => MockClient(
          (request) async => _jsonResponse(_envelope(_garmentJson(605))),
        ),
      );

      await expectLater(
        http.runWithClient(
          () => GarmentService().deleteGarment(605),
          () => MockClient((request) async => http.Response('', 500)),
        ),
        throwsA(isA<Exception>()),
      );

      // A throwing client proves this is served from cache.
      final cached = await http.runWithClient(
        () => GarmentService().getGarment(605),
        () => MockClient((request) async {
          throw StateError('should not hit the network for a cached garment');
        }),
      );
      expect(cached.id, 605);
    });
  });

  group('getSubCategories', () {
    test('GETs the lists and parses them', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope([
            {
              'category': 'Accessory',
              'options': [
                {'value': 'Tote bag', 'label': '托特包'},
                {'value': 'Other', 'label': '其他'},
              ],
            },
          ]),
        );
      });

      final catalog = await http.runWithClient(
        () => GarmentService().getSubCategories(),
        () => client,
      );

      expect(captured.method, 'GET');
      expect(captured.url.path, endsWith('/garments/sub-categories'));
      expect(captured.url.queryParameters, isEmpty);
      expect(catalog.labelFor('Tote bag'), '托特包');

      await http.runWithClient(
        () => GarmentService().getSubCategories(allGenders: true),
        () => client,
      );
      expect(captured.url.queryParameters, {'gender': 'all'});
    });

    test('a body without the list throws', () async {
      final client = MockClient(
        (_) async => _jsonResponse(_envelope({'items': []})),
      );
      await expectLater(
        http.runWithClient(
          () => GarmentService().getSubCategories(),
          () => client,
        ),
        throwsException,
      );
    });
  });

  group('updateGarment', () {
    test(
      'throws immediately when the garment has no id, without a network call',
      () async {
        final client = MockClient((request) async {
          throw StateError('should not attempt a request without an id');
        });

        final garment = Garment(
          name: 'No Id',
          category: GarmentCategory.top,
          subCategory: '',
          uploadUrl: '',
          objectName: '',
        );

        await expectLater(
          http.runWithClient(
            () => GarmentService().updateGarment(garment),
            () => client,
          ),
          throwsA(isA<Exception>()),
        );
      },
    );

    test('PATCHes /{id} with the garment payload', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(303)));
      });

      final garment = Garment(
        id: 303,
        name: 'Updated Name',
        category: GarmentCategory.top,
        subCategory: '',
        uploadUrl: '',
        objectName: '',
      );

      final result = await http.runWithClient(
        () => GarmentService().updateGarment(garment),
        () => client,
      );

      expect(result.id, 303);
      expect(captured.method, 'PATCH');
      expect(captured.url.toString(), '$_base/303');
    });

    // The backend's Pydantic `date` 422s on a datetime with a time part.
    test('sends a date-only purchase_date in the PATCH payload', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(305)));
      });

      final garment = Garment(
        id: 305,
        name: 'Dated',
        category: GarmentCategory.top,
        subCategory: '',
        uploadUrl: '',
        objectName: '',
        purchaseDate: DateTime(2025, 3, 14, 9, 30),
      );

      await http.runWithClient(
        () => GarmentService().updateGarment(garment),
        () => client,
      );

      expect(
        (jsonDecode(captured.body) as Map<String, dynamic>)['purchase_date'],
        '2025-03-14',
      );
    });

    // object_name / image_url in a PATCH are a 400 FIELD_NOT_EDITABLE;
    // thickness / formality must be 1–5.
    test('omits non-editable fields and unset scales from the PATCH', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(306)));
      });

      final garment = Garment(
        id: 306,
        name: 'Clean',
        category: GarmentCategory.bottom,
        subCategory: 'Jeans',
        uploadUrl: 'https://upload',
        objectName: 'g/306.webp',
        imageUrl: 'https://image',
        price: 1490,
      );

      await http.runWithClient(
        () => GarmentService().updateGarment(garment),
        () => client,
      );

      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload.containsKey('object_name'), isFalse);
      expect(payload.containsKey('image_url'), isFalse);
      expect(payload.containsKey('thickness'), isFalse);
      expect(payload.containsKey('formality'), isFalse);
      expect(payload['fit'], isNull);
      expect(payload.containsKey('fit'), isTrue);
      expect(payload['price'], 1490);
      expect(payload['category'], 'Bottom');
    });

    test('sends only the attributes the category supports', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonResponse(_envelope(_garmentJson(307)));
      });

      const base = Garment(
        id: 307,
        name: 'Attrs',
        category: GarmentCategory.bottom,
        subCategory: '',
        uploadUrl: '',
        objectName: '',
        fit: 'Relaxed',
        silhouette: 'Tapered',
        sleeveLength: 'Long',
        cropLength: 'Nine-length',
        closure: 'Button',
      );

      await http.runWithClient(() async {
        await GarmentService().updateGarment(base);
        await GarmentService().updateGarment(
          base.copyWith(category: GarmentCategory.outer),
        );
        await GarmentService().updateGarment(
          base.copyWith(category: GarmentCategory.top, cropLength: ''),
        );
        await GarmentService().updateGarment(
          base.copyWith(category: GarmentCategory.shoes),
        );
      }, () => client);

      // Bottom: no sleeve_length.
      expect(bodies[0]['fit'], 'Relaxed');
      expect(bodies[0]['silhouette'], 'Tapered');
      expect(bodies[0]['crop_length'], 'Nine-length');
      expect(bodies[0].containsKey('sleeve_length'), isFalse);
      expect(bodies[0].containsKey('closure'), isFalse);
      // Outer: closure.
      expect(bodies[1]['closure'], 'Button');
      // Top: no crop_length or closure.
      expect(bodies[2]['sleeve_length'], 'Long');
      expect(bodies[2].containsKey('crop_length'), isFalse);
      expect(bodies[2].containsKey('closure'), isFalse);
      // Shoes: none of them.
      for (final key in [
        'fit',
        'silhouette',
        'sleeve_length',
        'closure',
        'crop_length',
      ]) {
        expect(bodies[3].containsKey(key), isFalse, reason: key);
      }
    });

    test('sends bag_details only for a bag that has them', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonResponse(_envelope(_garmentJson(309)));
      });
      const bag = Garment(
        id: 309,
        name: 'Sacoche',
        category: GarmentCategory.accessory,
        subCategory: 'Bag',
        uploadUrl: '',
        objectName: '',
        bagDetails: BagDetails(bagType: BagType.sacoche, bodyWidthCm: 25),
      );

      await http.runWithClient(() async {
        await GarmentService().updateGarment(bag);
        // No longer a bag: the backend clears it, sending it would 400.
        await GarmentService().updateGarment(bag.copyWith(subCategory: 'Cap'));
        // A legacy bag nobody filled in: nothing to send.
        await GarmentService().updateGarment(
          bag.copyWith(clearBagDetails: true),
        );
      }, () => client);

      expect(bodies[0]['bag_details'], {
        'bag_type': 'sacoche',
        'body_width_cm': 25.0,
        'strap_width_class': null,
      });
      expect(bodies[1].containsKey('bag_details'), isFalse);
      expect(bodies[2].containsKey('bag_details'), isFalse);
    });

    test('sends top_details, set fields only, only for a top', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonResponse(_envelope(_garmentJson(310)));
      });
      const tee = Garment(
        id: 310,
        name: 'Tee',
        category: GarmentCategory.top,
        subCategory: 'T-shirt',
        uploadUrl: '',
        objectName: '',
        topDetails: TopDetails(necklineRib: NecklineRib.thin),
      );

      await http.runWithClient(() async {
        await GarmentService().updateGarment(tee);
        // No longer a top: the backend clears it, sending it would 400.
        await GarmentService().updateGarment(
          tee.copyWith(category: GarmentCategory.outer),
        );
        await GarmentService().updateGarment(
          tee.copyWith(clearTopDetails: true),
        );
      }, () => client);

      expect(bodies[0]['top_details'], {'neckline_rib': 'thin'});
      expect(bodies[1].containsKey('top_details'), isFalse);
      expect(bodies[2].containsKey('top_details'), isFalse);
    });

    test('never sends a null crop_length', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(_garmentJson(308)));
      });

      await http.runWithClient(
        () => GarmentService().updateGarment(
          const Garment(
            id: 308,
            name: 'No crop',
            category: GarmentCategory.bottom,
            subCategory: '',
            uploadUrl: '',
            objectName: '',
          ),
        ),
        () => client,
      );

      final payload = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(payload.containsKey('crop_length'), isFalse);
      expect(payload['silhouette'], isNull);
    });

    test('always sends style: a value, or null to clear only the L3', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonResponse(_envelope(_garmentJson(309)));
      });
      const base = Garment(
        id: 309,
        name: 'Shirt',
        category: GarmentCategory.top,
        subCategory: 'Shirts',
        style: 'Overshirt',
        uploadUrl: '',
        objectName: '',
      );

      await http.runWithClient(() async {
        await GarmentService().updateGarment(base);
        await GarmentService().updateGarment(base.copyWith(clearStyle: true));
      }, () => client);

      expect(bodies[0]['style'], 'Overshirt');
      expect(bodies[1].containsKey('style'), isTrue);
      expect(bodies[1]['style'], isNull);
      expect(bodies[1]['sub_category'], 'Shirts');
    });
  });

  group('getOriginalPhoto', () {
    setUp(() => GarmentService().clearGarmentCache());

    test('returns the signed URL from original-photo', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'url': 'https://storage.example.com/o.jpg',
            'cache_key': 'orig-42-v1',
            'expires_at': DateTime.now()
                .toUtc()
                .add(const Duration(minutes: 15))
                .toIso8601String(),
          }),
        );
      });

      final photo = await http.runWithClient(
        () => GarmentService().getOriginalPhoto(42),
        () => client,
      );
      expect(captured.method, 'GET');
      expect(captured.url.toString(), '$_base/42/original-photo');
      expect(photo.url, 'https://storage.example.com/o.jpg');
      expect(photo.cacheKey, 'orig-42-v1');
    });

    test('reuses a still-valid URL until refresh or expiry', () async {
      var requests = 0;
      var expiresAt = DateTime.now().toUtc().add(const Duration(minutes: 15));
      final client = MockClient((request) async {
        requests++;
        return _jsonResponse(
          _envelope({
            'url': 'https://storage.example.com/o-$requests.jpg',
            'expires_at': expiresAt.toIso8601String(),
          }),
        );
      });

      await http.runWithClient(() async {
        final service = GarmentService();
        expect((await service.getOriginalPhoto(43)).url, endsWith('o-1.jpg'));
        expect(service.cachedOriginalPhoto(43)?.url, endsWith('o-1.jpg'));
        expect((await service.getOriginalPhoto(43)).url, endsWith('o-1.jpg'));
        expect(requests, 1);

        expect(
          (await service.getOriginalPhoto(43, refresh: true)).url,
          endsWith('o-2.jpg'),
        );
        expect(requests, 2);

        // Within a minute of expiring counts as expired.
        expiresAt = DateTime.now().toUtc().add(const Duration(seconds: 30));
        await service.getOriginalPhoto(43, refresh: true);
        expect(service.cachedOriginalPhoto(43), isNull);

        service.clearGarmentCache();
        expect(service.cachedOriginalPhoto(43), isNull);
      }, () => client);
    });

    test('a garment without an original fails with its error code', () async {
      final client = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'success': false,
            'message': 'no original',
            'error_code': 'GARMENT_ORIGINAL_NOT_FOUND',
            'data': null,
          }),
          404,
        ),
      );

      await expectLater(
        http.runWithClient(
          () => GarmentService().getOriginalPhoto(42),
          () => client,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            'GARMENT_ORIGINAL_NOT_FOUND',
          ),
        ),
      );
    });
  });

  group('analyzeGarment', () {
    test('sends a multipart request and parses metadata', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'metadata': {'color': 'navy'},
          }),
        );
      });

      final result = await http.runWithClient(
        () => GarmentService().analyzeGarment(tempFile.path),
        () => client,
      );

      expect(captured.method, 'POST');
      expect(captured.url.toString(), '$_base/analyze-instant');
      expect(result.metadata, {'color': 'navy'});
      expect(result.processedImagePath, isNull);
      expect(result.flatLayToken, isNull);
      expect(result.analysisToken, isNull);
    });

    test('a worn photo carries the flat-lay token', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'metadata': {'category': 'Top'},
            'flat_lay_available': true,
            'flat_lay_token': 'tok-1',
            'analysis_token': 'tok-1',
          }),
        ),
      );

      final result = await http.runWithClient(
        () => GarmentService().analyzeGarment(tempFile.path),
        () => client,
      );
      expect(result.flatLayToken, 'tok-1');
      expect(result.analysisToken, 'tok-1');
    });

    test(
      'a photo that needs no flat-lay still carries its analysis token',
      () async {
        final tempFile = await _writeTempJpeg();
        addTearDown(() => tempFile.delete());
        final client = MockClient(
          (request) async => _jsonResponse(
            _envelope({
              'metadata': {'category': 'Top'},
              'flat_lay_available': false,
              'flat_lay_token': null,
              'analysis_token': 'an-2',
            }),
          ),
        );

        final result = await http.runWithClient(
          () => GarmentService().analyzeGarment(tempFile.path),
          () => client,
        );
        expect(result.flatLayToken, isNull);
        expect(result.analysisToken, 'an-2');
      },
    );
  });

  group('flat-lay', () {
    test('a lost reply is resent with the same token', () async {
      final requests = <http.Request>[];
      var attempts = 0;
      final client = MockClient((request) async {
        requests.add(request);
        if (++attempts == 1) throw http.ClientException('connection reset');
        return _jsonResponse(_envelope({'processed_image_base64': ''}));
      });

      // An empty image is an error, but only after the resend.
      await expectLater(
        http.runWithClient(
          () => GarmentService().generateFlatLay('tok-2'),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
      expect(requests.map((r) => '${r.method} ${r.url}'), [
        'POST $_base/flat-lay/tok-2',
        'POST $_base/flat-lay/tok-2',
      ]);
    });

    test("a re-analysis token returns and caches the garment with its new "
        'image', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => Directory.systemTemp.path,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final requests = <String>[];
      final client = MockClient((request) async {
        requests.add('${request.method} ${request.url}');
        return _jsonResponse(
          _envelope({
            'processed_image_base64': base64Encode([1, 2, 3]),
            'garment': {
              ..._garmentJson(9206, imageUrl: 'https://img.test/new.webp'),
              'image_cache_key': 'new-key',
            },
          }),
        );
      });

      final result = await http.runWithClient(
        () => GarmentService().generateFlatLay('tok-5'),
        () => client,
      );
      expect(result.garment?.imageCacheKey, 'new-key');

      final cached = await http.runWithClient(
        () => GarmentService().getGarment(9206),
        () => client,
      );
      expect(cached.imageUrl, 'https://img.test/new.webp');
      expect(requests, ['POST $_base/flat-lay/tok-5']);
    });

    test('a failure other than in-progress is not resent', () async {
      var attempts = 0;
      final client = MockClient((request) async {
        attempts++;
        return _jsonResponse({
          'success': false,
          'message': 'failed',
          'data': null,
          'error_code': 'FLAT_LAY_FAILED',
        }, status: 500);
      });

      await expectLater(
        http.runWithClient(
          () => GarmentService().generateFlatLay('tok-3'),
          () => client,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            'FLAT_LAY_FAILED',
          ),
        ),
      );
      expect(attempts, 1);
    });

    test('discard deletes the token; already gone counts as done', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return _jsonResponse({
          'success': false,
          'message': 'gone',
          'data': null,
          'error_code': 'FLAT_LAY_REQUEST_NOT_FOUND',
        }, status: 404);
      });

      await http.runWithClient(
        () => GarmentService().discardFlatLay('tok-4'),
        () => client,
      );
      expect(requests.single.method, 'DELETE');
      expect(requests.single.url.toString(), '$_base/flat-lay/tok-4');
    });
  });

  group('reanalyzeGarment', () {
    test(
      'downloads the stored photo and posts it to analyze-instant',
      () async {
        final imageUrl = _freshSignedUrl();
        final pngHeader = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.toString() == '$_base/9201') {
            return _jsonResponse(
              _envelope(_garmentJson(9201, imageUrl: imageUrl)),
            );
          }
          if (request.url.toString() == imageUrl) {
            return http.Response.bytes(pngHeader, 200);
          }
          return _jsonResponse(
            _envelope({
              'metadata': {'category': 'Bottom', 'thickness': 3},
              'processed_image_base64': '',
            }),
          );
        });

        final result = await http.runWithClient(
          () => GarmentService().reanalyzeGarment(9201),
          () => client,
        );
        final metadata = result.metadata;
        expect(result.flatLayToken, isNull);

        expect(requests.map((r) => r.url.toString()), [
          '$_base/9201',
          imageUrl,
          '$_base/analyze-instant',
        ]);
        expect(requests[1].headers.containsKey('Authorization'), isFalse);
        final upload = requests[2];
        expect(upload.method, 'POST');
        expect(upload.headers['content-type'], startsWith('multipart/'));
        final body = latin1.decode(upload.bodyBytes);
        expect(body, contains('filename="garment.png"'));
        expect(body, contains('content-type: image/png'));
        expect(metadata, {'category': 'Bottom', 'thickness': 3});
      },
    );

    test('with a kept original, the backend analyzes it and may offer a '
        'flat-lay; nothing is downloaded', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.toString() == '$_base/9203') {
          return _jsonResponse(
            _envelope({
              ..._garmentJson(9203, imageUrl: _freshSignedUrl()),
              'has_original_photo': true,
            }),
          );
        }
        return _jsonResponse(
          _envelope({
            'metadata': {'category': 'Top'},
            'is_worn_on_person': true,
            'flat_lay_available': true,
            'flat_lay_token': 'tok-r',
          }),
        );
      });

      final result = await http.runWithClient(
        () => GarmentService().reanalyzeGarment(9203),
        () => client,
      );

      expect(requests.map((r) => '${r.method} ${r.url}'), [
        'GET $_base/9203',
        'POST $_base/9203/reanalyze',
      ]);
      expect(result.metadata, {'category': 'Top'});
      expect(result.flatLayToken, 'tok-r');
    });

    for (final (label, id, code) in [
      ('the original is gone', 9204, 'GARMENT_ORIGINAL_NOT_FOUND'),
      ('the backend predates the endpoint', 9207, null),
    ]) {
      test('$label: falls back to the current photo', () async {
        final imageUrl = _freshSignedUrl();
        final requests = <String>[];
        final client = MockClient((request) async {
          final url = request.url.toString();
          requests.add('${request.method} $url');
          if (url == '$_base/$id') {
            return _jsonResponse(
              _envelope({
                ..._garmentJson(id, imageUrl: imageUrl),
                'has_original_photo': true,
              }),
            );
          }
          if (url == '$_base/$id/reanalyze') {
            return _jsonResponse({
              'success': false,
              'message': 'gone',
              'data': null,
              'error_code': code,
            }, status: 404);
          }
          if (url == imageUrl) return http.Response.bytes([0xFF, 0xD8], 200);
          return _jsonResponse(
            _envelope({
              'metadata': {'category': 'Top'},
            }),
          );
        });

        final result = await http.runWithClient(
          () => GarmentService().reanalyzeGarment(id),
          () => client,
        );

        expect(requests, [
          'GET $_base/$id',
          'POST $_base/$id/reanalyze',
          'GET $imageUrl',
          'POST $_base/analyze-instant',
        ]);
        expect(result.flatLayToken, isNull);
      });
    }

    test('a hidden garment with an original re-analyzes its current photo '
        '(the backend refuses its original)', () async {
      final imageUrl = _freshSignedUrl();
      final requests = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        requests.add('${request.method} $url');
        if (url == '$_base/9208') {
          return _jsonResponse(
            _envelope({
              ..._garmentJson(9208, imageUrl: imageUrl),
              'has_original_photo': true,
              'is_deleted': true,
            }),
          );
        }
        if (url == imageUrl) return http.Response.bytes([0xFF, 0xD8], 200);
        return _jsonResponse(
          _envelope({
            'metadata': {'category': 'Top'},
          }),
        );
      });

      await http.runWithClient(
        () => GarmentService().reanalyzeGarment(9208),
        () => client,
      );
      expect(requests, [
        'GET $_base/9208',
        'GET $imageUrl',
        'POST $_base/analyze-instant',
      ]);
    });

    test('a garment that is gone is not re-analyzed another way', () async {
      final requests = <String>[];
      final client = MockClient((request) async {
        final url = request.url.toString();
        requests.add(url);
        if (url == '$_base/9205') {
          return _jsonResponse(
            _envelope({
              ..._garmentJson(9205, imageUrl: _freshSignedUrl()),
              'has_original_photo': true,
            }),
          );
        }
        return _jsonResponse({
          'success': false,
          'message': 'gone',
          'data': null,
          'error_code': 'GARMENT_NOT_FOUND',
        }, status: 404);
      });

      await expectLater(
        http.runWithClient(
          () => GarmentService().reanalyzeGarment(9205),
          () => client,
        ),
        throwsA(isA<ApiException>()),
      );
      expect(requests, ['$_base/9205', '$_base/9205/reanalyze']);
    });

    test('throws when the photo download fails', () async {
      final imageUrl = _freshSignedUrl();
      var analyzed = false;
      final client = MockClient((request) async {
        if (request.url.toString() == '$_base/9202') {
          return _jsonResponse(
            _envelope(_garmentJson(9202, imageUrl: imageUrl)),
          );
        }
        if (request.url.toString() == imageUrl) {
          return http.Response('', 403);
        }
        analyzed = true;
        return _jsonResponse(_envelope({'metadata': {}}));
      });

      await expectLater(
        http.runWithClient(
          () => GarmentService().reanalyzeGarment(9202),
          () => client,
        ),
        throwsException,
      );
      expect(analyzed, isFalse);
    });
  });

  group('putJpegToSignedUrl', () {
    test('PUTs the file bytes as image/jpeg to the signed url', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('', 200);
      });

      await http.runWithClient(
        () => GarmentService().putJpegToSignedUrl(
          'https://upload.example.com/signed',
          tempFile.path,
        ),
        () => client,
      );

      expect(captured.method, 'PUT');
      expect(captured.url.toString(), 'https://upload.example.com/signed');
      expect(captured.headers['Content-Type'], 'image/jpeg');
      expect(captured.bodyBytes, [0xFF, 0xD8, 0xFF, 0xD9]);
    });

    test('throws with the status code on a non-2xx response', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      final client = MockClient((_) async => http.Response('denied', 403));

      await expectLater(
        http.runWithClient(
          () =>
              GarmentService().putJpegToSignedUrl('https://x/y', tempFile.path),
          () => client,
        ),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('403'),
          ),
        ),
      );
    });
  });

  group('closet-analysis Idempotency-Key', () {
    late DateTime clock;
    late List<http.Request> sent;

    final ok = _jsonResponse(
      _envelope({
        'versatility': {'level': 6, 'label': 'Versatile'},
        'outfit_ideas': <Object?>[],
        'similar_garments': <Object?>[],
      }),
    );
    http.Response error(String? code, int status) => _jsonResponse({
      'success': false,
      'message': 'm',
      'data': null,
      'error_code': code,
    }, status: status);
    final running = error('CLOSET_ANALYSIS_IN_PROGRESS', 409);

    setUp(() {
      clock = DateTime(2026, 12, 22, 10);
      sent = [];
      GarmentService.closetAnalysisNow = () => clock;
      GarmentService.closetAnalysisSleep = (d) async => clock = clock.add(d);
    });
    tearDown(() async {
      GarmentService.closetAnalysisNow = DateTime.now;
      GarmentService.closetAnalysisSleep = Future<void>.delayed;
      await GarmentService().clearClosetAnalysisCache();
    });

    /// Signs [userId] in, as a token whose `sub` names it.
    void signIn(String userId) {
      String part(Object json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      setUpFakeAuth(
        accessToken: '${part({'alg': 'none'})}.${part({'sub': userId})}.sig',
      );
    }

    /// Serves [replies] in order (a thrown one is thrown), recording requests.
    Future<T> run<T>(List<Object> replies, Future<T> Function() body) {
      var i = 0;
      final client = MockClient((request) async {
        sent.add(request);
        final reply = replies[min(i++, replies.length - 1)];
        if (reply is Exception) throw reply;
        return reply as http.Response;
      });
      return http.runWithClient(body, () => client);
    }

    String keyOf(http.Request r) => r.headers['Idempotency-Key']!;

    test('a 409 IN_PROGRESS is resent with the same key and body', () async {
      final result = await run([
        running,
        running,
        ok,
      ], () => GarmentService().closetAnalysis(9300, locale: 'en'));
      expect(result.versatility.level, 6);
      expect(sent, hasLength(3));
      expect(sent.map(keyOf).toSet(), hasLength(1));
      expect(sent.map((r) => r.body).toSet(), {'{"garment_id":9300}'});
      // the operation ended: the next analysis is a new one
      await run([
        ok,
      ], () => GarmentService().closetAnalysis(9300, locale: 'en'));
      expect(keyOf(sent.last), isNot(keyOf(sent.first)));
    });

    test('a lost reply is not resent before the key is known to be honoured, '
        'and the next analysis reuses its key', () async {
      await expectLater(
        run([
          http.ClientException('reset'),
        ], () => GarmentService().closetAnalysis(9301, locale: 'en')),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      expect(sent, hasLength(1));
      final prefs = await SharedPreferences.getInstance();
      Iterable<String> pendingKeys() =>
          prefs.getKeys().where((k) => k.contains('pending'));
      expect(pendingKeys(), hasLength(1));

      await run([
        ok,
      ], () => GarmentService().closetAnalysis(9301, locale: 'en'));
      expect(keyOf(sent[1]), keyOf(sent[0]));
      expect(pendingKeys(), isEmpty);
    });

    test('a lost reply after a 409 is resent under the same key', () async {
      final result = await run([
        running,
        TimeoutException('slow'),
        error(null, 503),
        ok,
      ], () => GarmentService().closetAnalysis(9302, locale: 'en'));
      expect(result.versatility.level, 6);
      expect(sent, hasLength(4));
      expect(sent.map(keyOf).toSet(), hasLength(1));
    });

    test('a bare gateway 503 counts as a lost reply', () async {
      await expectLater(
        run([
          error(null, 503),
        ], () => GarmentService().closetAnalysis(9303, locale: 'en')),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
    });

    for (final (name, reply) in [
      ('a bare 500 (no error_code)', http.Response('<html>oops</html>', 500)),
      ('the catch-all 500', error('INTERNAL_SERVER_ERROR', 500)),
      ('an unreadable 2xx', http.Response('not json', 200)),
      ('a 2xx without data', _jsonResponse(_envelope(null))),
    ]) {
      test(
        '$name may follow the charge: unknown, and the key is kept',
        () async {
          await expectLater(
            run([
              reply,
            ], () => GarmentService().closetAnalysis(9309, locale: 'en')),
            throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
          );
          expect(sent, hasLength(1));
          await run([
            ok,
          ], () => GarmentService().closetAnalysis(9309, locale: 'en'));
          expect(keyOf(sent[1]), keyOf(sent[0]));
        },
      );
    }

    for (final (code, status) in [
      ('AI_GENERATION_FAILED', 500),
      ('CLOSET_ANALYSIS_TIMED_OUT', 504),
      ('CLOSET_ANALYSIS_EXPIRED', 504),
      ('IDEMPOTENCY_KEY_REUSED', 409),
      ('INSUFFICIENT_POINTS', 402),
    ]) {
      test(
        '$code is final: thrown once, and the next analysis gets a new key',
        () async {
          await expectLater(
            run([
              error(code, status),
            ], () => GarmentService().closetAnalysis(9304, locale: 'en')),
            throwsA(
              isA<ClosetAnalysisException>()
                  .having((e) => e.errorCode, 'errorCode', code)
                  .having((e) => e.statusCode, 'statusCode', status),
            ),
          );
          expect(sent, hasLength(1));
          await run([
            ok,
          ], () => GarmentService().closetAnalysis(9304, locale: 'en'));
          expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
        },
      );
    }

    test('still running when the wait budget ends: unknown, nothing sent '
        'after the deadline, key kept', () async {
      await expectLater(
        run([
          running,
        ], () => GarmentService().closetAnalysis(9305, locale: 'en')),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      final started = DateTime(2026, 12, 22, 10);
      expect(
        clock.difference(started),
        lessThanOrEqualTo(GarmentService.closetAnalysisWaitBudget),
      );
      expect(sent.length, inInclusiveRange(8, 15));
      expect(sent.map(keyOf).toSet(), hasLength(1));
      await run([
        ok,
      ], () => GarmentService().closetAnalysis(9305, locale: 'en'));
      expect(keyOf(sent.last), keyOf(sent.first));
    });

    test('a kept key stands for keptKeyMaxAge: a retry within it replays, '
        'one after it is a new analysis', () async {
      Future<void> lose() => expectLater(
        run([
          http.ClientException('reset'),
        ], () => GarmentService().closetAnalysis(9306, locale: 'en')),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      await lose();
      clock = clock.add(keptKeyMaxAge - const Duration(minutes: 1));
      await lose();
      expect(keyOf(sent[1]), keyOf(sent[0]));
      clock = clock.add(const Duration(minutes: 1));
      await run([
        ok,
      ], () => GarmentService().closetAnalysis(9306, locale: 'en'));
      expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
    });

    test('a preview\'s kept key expires too', () async {
      Future<void> preview() => GarmentService().closetAnalysis(
        null,
        fields: {'category': 'Top'},
        locale: 'en',
      );
      await expectLater(
        run([http.ClientException('x')], preview),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      clock = clock.add(keptKeyMaxAge);
      await run([ok], preview);
      expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
    });

    test(
      'a preview keeps its key only for the same fields, in memory',
      () async {
        Future<void> preview(Map<String, dynamic> fields) =>
            GarmentService().closetAnalysis(null, fields: fields, locale: 'en');
        await expectLater(
          run([http.ClientException('x')], () => preview({'category': 'Top'})),
          throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
        );
        await expectLater(
          run([http.ClientException('x')], () => preview({'category': 'Top'})),
          throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
        );
        expect(keyOf(sent[1]), keyOf(sent[0]));
        await run([ok], () => preview({'category': 'Bottom'}));
        expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys().where((k) => k.contains('pending')), isEmpty);
      },
    );

    test('a saved garment keeps its key only while its fields are unchanged, '
        'and the fields are never sent', () async {
      Future<void> analyze(Map<String, dynamic> fields) =>
          GarmentService().closetAnalysis(9308, fields: fields, locale: 'en');
      await expectLater(
        run([http.ClientException('x')], () => analyze({'color': 'Black'})),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      await expectLater(
        run([http.ClientException('x')], () => analyze({'color': 'Black'})),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      expect(keyOf(sent[1]), keyOf(sent[0]));
      await run([ok], () => analyze({'color': 'Navy'}));
      expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
      expect(sent.map((r) => r.body).toSet(), {'{"garment_id":9308}'});
    });

    test('a sign-out keeps a saved garment\'s key for its own account only: '
        'the same account replays it, another never sees it', () async {
      signIn('41');
      await expectLater(
        run([
          http.ClientException('x'),
        ], () => GarmentService().closetAnalysis(9307, locale: 'en')),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      await GarmentService().clearClosetAnalysisCache();

      signIn('42');
      await run([error('GARMENT_NOT_FOUND', 404), ok], () async {
        await expectLater(
          GarmentService().closetAnalysis(9307, locale: 'en'),
          throwsA(isA<ClosetAnalysisException>()),
        );
      });
      expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
      await GarmentService().clearClosetAnalysisCache();

      signIn('41');
      await run([
        ok,
      ], () => GarmentService().closetAnalysis(9307, locale: 'en'));
      expect(keyOf(sent[2]), keyOf(sent[0]));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys().where((k) => k.contains('pending')), isEmpty);
    });

    test('a sign-out drops an unsaved garment\'s key', () async {
      Future<void> preview() => GarmentService().closetAnalysis(
        null,
        fields: {'category': 'Top'},
        locale: 'en',
      );
      await expectLater(
        run([http.ClientException('x')], preview),
        throwsA(isA<ClosetAnalysisOutcomeUnknown>()),
      );
      await GarmentService().clearClosetAnalysisCache();
      await run([ok], preview);
      expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
    });
  });

  group('closet-analysis cache', () {
    Map<String, dynamic> versatilityJson({
      int level = 8,
      String label = 'Versatile',
    }) => {'level': level, 'label': label};

    test(
      'preview mode sends only the form fields, without garment_id',
      () async {
        late http.Request captured;
        final client = MockClient((request) async {
          captured = request;
          return _jsonResponse(
            _envelope({
              'versatility': versatilityJson(),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          );
        });

        await http.runWithClient(
          () => GarmentService().closetAnalysis(
            null,
            fields: {'category': 'Bottom', 'crop_length': 'Shorts'},
            locale: 'en',
          ),
          () => client,
        );

        expect(jsonDecode(captured.body), {
          'category': 'Bottom',
          'crop_length': 'Shorts',
        });
      },
    );

    test('existing-garment mode sends only garment_id', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'versatility': versatilityJson(),
            'outfit_ideas': <Object?>[],
            'similar_garments': <Object?>[],
          }),
        );
      });

      await http.runWithClient(
        () => GarmentService().closetAnalysis(
          9100,
          fields: {'category': 'Top'},
          locale: 'en',
        ),
        () => client,
      );

      expect(jsonDecode(captured.body), {'garment_id': 9100});
    });

    test(
      'closetAnalysis persists its result for cachedClosetAnalysis to read back',
      () async {
        final client = MockClient(
          (_) async => _jsonResponse(
            _envelope({
              'versatility': versatilityJson(),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          ),
        );

        await http.runWithClient(
          () => GarmentService().closetAnalysis(9101, locale: 'en'),
          () => client,
        );

        final cached = await GarmentService().cachedClosetAnalysis(
          9101,
          locale: 'en',
        );
        expect(cached, isNotNull);
        expect(cached!.versatility.level, 8);
        expect(cached.versatility.label, VersatilityLabel.versatile);
      },
    );

    test(
      'cachedClosetAnalysis returns null when nothing was ever analyzed',
      () async {
        final cached = await GarmentService().cachedClosetAnalysis(
          9102,
          locale: 'en',
        );
        expect(cached, isNull);
      },
    );

    test('cachedClosetAnalysis reads a result already on local storage — the '
        '"survives an app restart" case, simulated by seeding storage '
        'directly rather than going through closetAnalysis() first', () async {
      SharedPreferences.setMockInitialValues({
        'closet_analysis_9103': jsonEncode({
          'analysis': {
            'versatility': versatilityJson(level: 6, label: 'Moderate'),
            'outfit_ideas': <Object?>[],
            'similar_garments': <Object?>[],
          },
          'analyzed_at': DateTime.now().toIso8601String(),
        }),
      });

      final cached = await GarmentService().cachedClosetAnalysis(
        9103,
        locale: 'en',
      );
      expect(cached, isNotNull);
      expect(cached!.versatility.level, 6);
      expect(cached.versatility.label, VersatilityLabel.moderate);
    });

    test(
      'idea titles are kept only in the locale they were written in',
      () async {
        SharedPreferences.setMockInitialValues({
          'closet_analysis_9120': jsonEncode({
            'analysis': {
              'versatility': versatilityJson(),
              'outfit_ideas': [
                {'title': '週末休閒', 'garments': <Object?>[]},
              ],
              'similar_garments': <Object?>[],
            },
            'analyzed_at': DateTime.now().toIso8601String(),
            'locale': 'zh-TW',
          }),
          'closet_analysis_9121': jsonEncode({
            'analysis': {
              'versatility': versatilityJson(),
              'outfit_ideas': [
                {'title': 'Weekend Casual', 'garments': <Object?>[]},
              ],
              'similar_garments': <Object?>[],
            },
            'analyzed_at': DateTime.now().toIso8601String(),
          }),
        });

        final same = await GarmentService().cachedClosetAnalysis(
          9120,
          locale: 'zh-TW',
        );
        expect(same!.outfitIdeas.single.title, '週末休閒');
        final other = await GarmentService().cachedClosetAnalysis(
          9120,
          locale: 'en',
        );
        expect(other!.outfitIdeas.single.title, isEmpty);
        final unrecorded = await GarmentService().cachedClosetAnalysis(
          9121,
          locale: 'en',
        );
        expect(unrecorded!.outfitIdeas.single.title, isEmpty);
      },
    );

    test(
      'a cache entry recorded long ago is still returned — no TTL expiry',
      () async {
        SharedPreferences.setMockInitialValues({
          'closet_analysis_9104': jsonEncode({
            'analysis': {
              'versatility': versatilityJson(),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            },
            'analyzed_at': DateTime.now()
                .subtract(const Duration(days: 30))
                .toIso8601String(),
          }),
        });

        final cached = await GarmentService().cachedClosetAnalysis(
          9104,
          locale: 'en',
        );
        expect(cached, isNotNull);
        expect(cached!.versatility.level, 8);
      },
    );

    test(
      'a second closetAnalysis call replaces the cached result on success',
      () async {
        var call = 0;
        final client = MockClient((_) async {
          call++;
          return _jsonResponse(
            _envelope({
              'versatility': versatilityJson(
                level: call == 1 ? 5 : 9,
                label: call == 1 ? 'Moderate' : 'Highly Versatile',
              ),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          );
        });

        await http.runWithClient(() async {
          await GarmentService().closetAnalysis(9105, locale: 'en');
          await GarmentService().closetAnalysis(9105, locale: 'en');
        }, () => client);

        final cached = await GarmentService().cachedClosetAnalysis(
          9105,
          locale: 'en',
        );
        expect(cached!.versatility.level, 9);
        expect(cached.versatility.label, VersatilityLabel.highlyVersatile);
      },
    );

    test('a failed closetAnalysis call leaves a previously-cached result '
        'untouched', () async {
      var call = 0;
      final client = MockClient((_) async {
        call++;
        if (call == 1) {
          return _jsonResponse(
            _envelope({
              'versatility': versatilityJson(),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          );
        }
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'boom',
            'data': null,
            'error_code': 'AI_GENERATION_FAILED',
          }),
          500,
        );
      });

      await http.runWithClient(() async {
        await GarmentService().closetAnalysis(9106, locale: 'en');
        await expectLater(
          GarmentService().closetAnalysis(9106, locale: 'en'),
          throwsA(isA<ClosetAnalysisException>()),
        );
      }, () => client);

      final cached = await GarmentService().cachedClosetAnalysis(
        9106,
        locale: 'en',
      );
      expect(cached, isNotNull);
      expect(cached!.versatility.level, 8);
    });

    test(
      'different garments cache independently, not overwriting each other',
      () async {
        final client = MockClient((request) async {
          final id =
              (jsonDecode(request.body) as Map<String, dynamic>)['garment_id']
                  as int;
          return _jsonResponse(
            _envelope({
              'versatility': versatilityJson(level: id == 9107 ? 3 : 7),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          );
        });

        await http.runWithClient(() async {
          await GarmentService().closetAnalysis(9107, locale: 'en');
          await GarmentService().closetAnalysis(9108, locale: 'en');
        }, () => client);

        final a = await GarmentService().cachedClosetAnalysis(
          9107,
          locale: 'en',
        );
        final b = await GarmentService().cachedClosetAnalysis(
          9108,
          locale: 'en',
        );
        expect(a!.versatility.level, 3);
        expect(b!.versatility.level, 7);
      },
    );

    test(
      'deleteGarment removes only that garment\'s cached analysis',
      () async {
        final client = MockClient((request) async {
          if (request.method == 'DELETE') return http.Response('', 200);
          final id =
              (jsonDecode(request.body) as Map<String, dynamic>)['garment_id']
                  as int;
          return _jsonResponse(
            _envelope({
              'versatility': versatilityJson(level: id == 9109 ? 2 : 4),
              'outfit_ideas': <Object?>[],
              'similar_garments': <Object?>[],
            }),
          );
        });

        await http.runWithClient(() async {
          await GarmentService().closetAnalysis(9109, locale: 'en');
          await GarmentService().closetAnalysis(9110, locale: 'en');
          await GarmentService().deleteGarment(9109);
        }, () => client);

        expect(
          await GarmentService().cachedClosetAnalysis(9109, locale: 'en'),
          isNull,
        );
        final survivor = await GarmentService().cachedClosetAnalysis(
          9110,
          locale: 'en',
        );
        expect(survivor, isNotNull);
        expect(survivor!.versatility.level, 4);
      },
    );

    test('clearClosetAnalysisCache wipes every persisted analysis', () async {
      final client = MockClient(
        (_) async => _jsonResponse(
          _envelope({
            'versatility': versatilityJson(),
            'outfit_ideas': <Object?>[],
            'similar_garments': <Object?>[],
          }),
        ),
      );

      await http.runWithClient(() async {
        await GarmentService().closetAnalysis(9111, locale: 'en');
        await GarmentService().closetAnalysis(9112, locale: 'en');
      }, () => client);

      await GarmentService().clearClosetAnalysisCache();

      expect(
        await GarmentService().cachedClosetAnalysis(9111, locale: 'en'),
        isNull,
      );
      expect(
        await GarmentService().cachedClosetAnalysis(9112, locale: 'en'),
        isNull,
      );
    });
  });
}

Future<File> _writeTempJpeg() async {
  final file = File(
    '${Directory.systemTemp.path}/garment_service_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );
  await file.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
  return file;
}
