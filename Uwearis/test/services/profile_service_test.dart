import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/utils/idempotency_key.dart';
import 'package:uwearis/core/services/profile_service.dart';
import 'package:uwearis/data/profile_data.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/users/me';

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

void main() {
  setUp(() {
    setUpFakeAuth();
    SharedPreferences.setMockInitialValues({});
  });

  group('getMyProfileData: profile fields', () {
    test('GETs the profile root and parses a typed UserProfile', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'name': 'Jason',
            'email': 'j@example.com',
            'gender': 'male',
            'location': 'Taipei',
            'avatar_object_url': 'https://img/a.png',
            'birthday': '1996-03-11',
            'height': 178,
            'weight': 70.5,
            'unit_system': 'metric',
          }),
        );
      });

      final profile = (await http.runWithClient(
        () => ProfileService().getMyProfileData(),
        () => client,
      )).profile;

      expect(captured.url.toString(), _base);
      expect(profile.name, 'Jason');
      expect(profile.email, 'j@example.com');
      expect(profile.gender, 'male');
      expect(profile.location, 'Taipei');
      expect(profile.avatarObjectUrl, 'https://img/a.png');
      expect(profile.birthDate, DateTime(1996, 3, 11));
      expect(profile.height, 178);
      expect(profile.weight, 70.5);
      expect(profile.unitSystem, 'metric');
    });

    test('tolerates a missing/blank birthday and absent fields', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({'name': 'Jason'})),
      );

      final profile = (await http.runWithClient(
        () => ProfileService().getMyProfileData(),
        () => client,
      )).profile;

      expect(profile.birthDate, isNull);
      expect(profile.height, isNull);
      expect(profile.gender, isNull);
    });
  });

  group('avatar upload flow', () {
    test(
      'uploadAvatar runs init-upload -> PUT -> complete and returns the final url',
      () async {
        final tempFile = await _writeTempJpeg();
        addTearDown(() => tempFile.delete());

        final requests = <http.Request>[];
        final client = MockClient((request) async {
          requests.add(request);
          if (request.url.toString() == '$_base/avatar/init-upload') {
            return _jsonResponse(
              _envelope({
                'upload_url': 'https://upload.example.com/x',
                'object_name': 'avatars/1.jpg',
              }),
            );
          }
          if (request.url.toString() == 'https://upload.example.com/x') {
            return http.Response('', 200);
          }
          return _jsonResponse(
            _envelope({
              'object_url': 'https://cdn.example.com/1.jpg',
              'object_cache_key': 'avatar-abc',
            }),
          );
        });

        final uploaded = await http.runWithClient(
          () => ProfileService().uploadAvatar(tempFile.path),
          () => client,
        );

        expect(uploaded.url, 'https://cdn.example.com/1.jpg');
        expect(uploaded.cacheKey, 'avatar-abc');
        expect(requests[0].url.toString(), '$_base/avatar/init-upload');
        expect(jsonDecode(requests[0].body), {'content_type': 'image/jpeg'});
        expect(requests[1].method, 'PUT');
        expect(requests[1].url.toString(), 'https://upload.example.com/x');
        expect(requests[2].url.toString(), '$_base/avatar/complete');
        expect(jsonDecode(requests[2].body), {'object_name': 'avatars/1.jpg'});
      },
    );

    test('uploadAvatar throws when complete is missing object_url', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      final client = MockClient((request) async {
        if (request.url.toString() == '$_base/avatar/init-upload') {
          return _jsonResponse(
            _envelope({
              'upload_url': 'https://upload.example.com/x',
              'object_name': 'avatars/1.jpg',
            }),
          );
        }
        if (request.url.toString() == 'https://upload.example.com/x') {
          return http.Response('', 200);
        }
        return _jsonResponse(_envelope({}));
      });

      await expectLater(
        http.runWithClient(
          () => ProfileService().uploadAvatar(tempFile.path),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('getMyAvatar reads avatar_object_url from the profile root', () async {
      final urls = <String>[];
      final client = MockClient((request) async {
        urls.add(request.url.toString());
        return _jsonResponse(
          _envelope({'avatar_object_url': 'https://cdn.example.com/a.jpg'}),
        );
      });

      final url = await http.runWithClient(
        () => ProfileService().getMyAvatar(),
        () => client,
      );
      expect(url, 'https://cdn.example.com/a.jpg');
      expect(urls, [_base]);
    });

    test('getMyAvatar returns null on a 404 instead of throwing', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null), status: 404),
      );

      final url = await http.runWithClient(
        () => ProfileService().getMyAvatar(),
        () => client,
      );
      expect(url, isNull);
    });

    // Body-ref and face-ref must reject a missing object_url like avatar.
    test('uploadBodyRef and uploadFaceRef throw when complete is missing '
        'object_url', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      Future<void> expectThrowsFor(
        Future<UploadedImage> Function(String) upload,
        String segment,
      ) {
        final client = MockClient((request) async {
          if (request.url.toString() == '$_base/$segment/init-upload') {
            return _jsonResponse(
              _envelope({
                'upload_url': 'https://upload.example.com/x',
                'object_name': 'x',
              }),
            );
          }
          if (request.url.toString() == 'https://upload.example.com/x') {
            return http.Response('', 200);
          }
          return _jsonResponse(_envelope({}));
        });
        return expectLater(
          http.runWithClient(() => upload(tempFile.path), () => client),
          throwsA(isA<Exception>()),
        );
      }

      await expectThrowsFor(
        (p) => ProfileService().uploadBodyRef(p),
        'body-reference',
      );
      await expectThrowsFor(
        (p) => ProfileService().uploadFaceRef(p),
        'face-reference',
      );
    });

    test('a stalled complete step surfaces a TimeoutException', () async {
      final tempFile = await _writeTempJpeg();
      addTearDown(() => tempFile.delete());

      await expectLater(
        http.runWithClient(
          () => ProfileService().uploadAvatar(tempFile.path),
          () => MockClient((request) async {
            if (request.url.toString() == '$_base/avatar/init-upload') {
              return _jsonResponse(
                _envelope({
                  'upload_url': 'https://upload.example.com/x',
                  'object_name': 'avatars/1.jpg',
                }),
              );
            }
            if (request.url.toString() == 'https://upload.example.com/x') {
              return http.Response('', 200);
            }
            throw TimeoutException('simulated slow complete');
          }),
        ),
        throwsA(isA<TimeoutException>()),
      );
    });
  });

  group('photo deletes', () {
    test('DELETE each photo at its own path', () async {
      final calls = <String>[];
      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url}');
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(() async {
        await ProfileService().deleteBodyRef();
        await ProfileService().deleteFaceRef();
      }, () => client);

      expect(calls, [
        'DELETE $_base/body-reference',
        'DELETE $_base/face-reference',
      ]);
    });

    test('PHOTO_NOT_FOUND (404) is treated as already deleted', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'success': false,
          'message': 'not found',
          'data': null,
          'error_code': 'PHOTO_NOT_FOUND',
        }, status: 404),
      );

      await http.runWithClient(
        () => ProfileService().deleteBodyRef(),
        () => client,
      );
    });

    test('a server error surfaces as an exception', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'success': false,
          'message': 'boom',
          'data': null,
          'error_code': 'INTERNAL_SERVER_ERROR',
        }, status: 500),
      );

      await expectLater(
        http.runWithClient(
          () => ProfileService().deleteFaceRef(),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('generateBaseModel', () {
    test('POSTs to base-model/generate with no request body and returns the '
        'object_url', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'object_url': 'https://cdn.example.com/base-model.jpg',
            'free_available': false,
          }),
        );
      });

      final generated = await http.runWithClient(
        () => ProfileService().generateBaseModel(
          mode: BaseModelGenerationMode.free,
          inputs: 'a',
        ),
        () => client,
      );

      expect(captured.method, 'POST');
      expect(captured.url.toString(), '$_base/base-model/generate');
      expect(jsonDecode(captured.body), {'mode': 'free'});
      expect(generated.image.url, 'https://cdn.example.com/base-model.jpg');
      expect(generated.freeAvailable, false);
    });

    test('throws when the response is missing object_url', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({})),
      );

      await expectLater(
        http.runWithClient(
          () => ProfileService().generateBaseModel(
            mode: BaseModelGenerationMode.points,
            inputs: 'a',
          ),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('throws when the backend reports an error', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'success': false,
          'message': 'no body reference',
          'data': null,
          'error_code': 'BODY_REFERENCE_NOT_FOUND',
        }, status: 400),
      );

      await expectLater(
        http.runWithClient(
          () => ProfileService().generateBaseModel(
            mode: BaseModelGenerationMode.points,
            inputs: 'a',
          ),
          () => client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('generateBaseModel keys', () {
    late DateTime clock;
    late List<http.Request> sent;

    http.Response error(String? code, int status) => _jsonResponse({
      'success': false,
      'message': 'x',
      'data': null,
      'error_code': code,
    }, status: status);
    final running = error('BASE_MODEL_GENERATION_IN_PROGRESS', 409);
    final done = _jsonResponse(
      _envelope({'object_url': 'https://cdn.example.com/m.jpg'}),
    );

    setUp(() {
      clock = DateTime(2026, 12, 23, 10);
      sent = [];
      ProfileService.baseModelNow = () => clock;
      ProfileService.baseModelSleep = (d) async => clock = clock.add(d);
      ProfileService.baseModelRandom = Random(1);
    });
    tearDown(() {
      ProfileService.baseModelNow = DateTime.now;
      ProfileService.baseModelSleep = Future<void>.delayed;
      ProfileService.baseModelRandom = Random();
    });

    void signIn(String userId) {
      String part(Object json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      setUpFakeAuth(
        accessToken: '${part({'alg': 'none'})}.${part({'sub': userId})}.sig',
      );
    }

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

    String? keyOf(http.Request r) => r.headers['Idempotency-Key'];
    Future<GeneratedBaseModel> gen({
      String? inputs = 'photos-1',
      BaseModelGenerationMode mode = BaseModelGenerationMode.points,
    }) => ProfileService().generateBaseModel(mode: mode, inputs: inputs);
    Future<void> lose(Future<Object?> Function() body) => expectLater(
      run([TimeoutException('lost')], body),
      throwsA(isA<BaseModelOutcomeUnknown>()),
    );

    test('a running generation is resent with the same key', () async {
      await run([running, running, done], gen);
      expect(sent, hasLength(3));
      expect(sent.map(keyOf).toSet(), hasLength(1));
      expect(keyOf(sent.first), isNotEmpty);
    });

    test('a lost reply after a running answer is resent; a first one is '
        'not, and the next try reuses its key', () async {
      await run([running, TimeoutException('lost'), done], gen);
      expect(sent.map(keyOf).toSet(), hasLength(1));
      sent.clear();
      await lose(gen);
      expect(sent, hasLength(1));
      await run([done], gen);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('still running when the wait ends keeps the key for '
        'keptKeyMaxAge from when it was made', () async {
      final made = clock;
      await expectLater(
        run([running], gen),
        throwsA(isA<BaseModelOutcomeUnknown>()),
      );
      final first = keyOf(sent.first);
      clock = made.add(keptKeyMaxAge - const Duration(minutes: 1));
      sent.clear();
      await lose(gen);
      expect(keyOf(sent.single), first);
      clock = made.add(keptKeyMaxAge);
      sent.clear();
      await run([done], gen);
      expect(keyOf(sent.single), isNot(first));
    });

    test('a 2xx without object_url may follow the charge: unknown, and the '
        'key is kept', () async {
      await expectLater(
        run([_jsonResponse(_envelope(<String, dynamic>{}))], gen),
        throwsA(isA<BaseModelOutcomeUnknown>()),
      );
      await run([done], gen);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('forgetPendingBaseModel ends the kept key', () async {
      await lose(gen);
      await ProfileService().forgetPendingBaseModel();
      await run([done], gen);
      expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
    });

    String? modeOf(http.Request r) =>
        (jsonDecode(r.body) as Map<String, dynamic>)['mode'] as String?;

    test('only a known change of inputs starts a new generation', () async {
      await lose(gen);
      await lose(gen);
      await lose(() => gen(inputs: 'photos-2'));
      final keys = sent.map(keyOf).toList();
      expect(keys[1], keys[0]);
      expect(keys[2], isNot(keys[1]));
    });

    test('unknown inputs (signing failed, a local edit not re-read) resume '
        'the pending generation', () async {
      await lose(gen);
      await lose(() => gen(inputs: null));
      await run([done], gen);
      expect(sent.map(keyOf).toSet(), hasLength(1));
    });

    test('a generation started with unknown inputs adopts the first known '
        'version instead of starting another', () async {
      await lose(() => gen(inputs: null));
      await lose(() => gen(inputs: 'photos-1'));
      await lose(() => gen(inputs: 'photos-1'));
      expect(sent.map(keyOf).toSet(), hasLength(1));
      await lose(() => gen(inputs: 'photos-2'));
      expect(keyOf(sent.last), isNot(keyOf(sent.first)));
    });

    test('another mode while one is pending resends the pending one with its '
        'own body', () async {
      await lose(() => gen(mode: BaseModelGenerationMode.free));
      await run([done], gen); // points now: the free one may have landed
      expect(keyOf(sent[1]), keyOf(sent[0]));
      expect(sent.map(modeOf), ['free', 'free']);
      await run([done], gen); // that answer ended it: a new one in points
      expect(keyOf(sent[2]), isNot(keyOf(sent[0])));
      expect(modeOf(sent[2]), 'points');
    });

    test(
      'a pending key survives a relaunch (a new service instance)',
      () async {
        await lose(gen);
        await run(
          [done],
          () => ProfileService().generateBaseModel(
            mode: BaseModelGenerationMode.points,
            inputs: 'photos-1',
          ),
        );
        expect(keyOf(sent[1]), keyOf(sent[0]));
      },
    );

    for (final (code, status) in [
      ('BASE_MODEL_GENERATION_FAILED', 500),
      ('BASE_MODEL_GENERATION_EXPIRED', 504),
      ('BASE_MODEL_SUPERSEDED', 409),
      ('BASE_MODEL_REFERENCE_CHANGED', 409),
      ('INSUFFICIENT_POINTS', 402),
    ]) {
      test('an answer ($code) ends the key', () async {
        await expectLater(
          run([error(code, status)], gen),
          throwsA(isA<ApiException>()),
        );
        await run([done], gen);
        expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
      });
    }

    test('a bare 500 (no error_code) is unknown and keeps the key', () async {
      await expectLater(
        run([http.Response('Internal Server Error', 500)], gen),
        throwsA(isA<BaseModelOutcomeUnknown>()),
      );
      await run([done], gen);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('the catch-all 500 (INTERNAL_SERVER_ERROR) is unknown and keeps '
        'the key', () async {
      await expectLater(
        run([error('INTERNAL_SERVER_ERROR', 500)], gen),
        throwsA(isA<BaseModelOutcomeUnknown>()),
      );
      await run([done], gen);
      expect(keyOf(sent[1]), keyOf(sent[0]));
    });

    test('keys are kept per account', () async {
      signIn('41');
      await lose(gen);
      signIn('42');
      await lose(gen);
      signIn('41');
      await run([done], gen);
      expect(keyOf(sent[1]), isNot(keyOf(sent[0])));
      expect(keyOf(sent[2]), keyOf(sent[0]));
    });
  });

  group('getMyProfileData', () {
    test('one GET to the profile root parses profile fields + the '
        'reference and base-model URLs together', () async {
      final urls = <String>[];
      final client = MockClient((request) async {
        urls.add(request.url.toString());
        return _jsonResponse(
          _envelope({
            'name': 'Jason',
            'height': 178,
            'weight': 70.5,
            'body_reference_object_url': 'https://cdn.example.com/body.jpg',
            'face_reference_object_url': 'https://cdn.example.com/face.jpg',
            'base_model_object_url': 'https://cdn.example.com/base-model.jpg',
            'base_model_free_available': false,
            'base_model_inputs_version': 'v-abc',
          }),
        );
      });

      final data = await http.runWithClient(
        () => ProfileService().getMyProfileData(),
        () => client,
      );

      expect(urls, [_base]);
      expect(data.profile.name, 'Jason');
      expect(data.profile.height, 178);
      expect(data.bodyRefUrl, 'https://cdn.example.com/body.jpg');
      expect(data.faceRefUrl, 'https://cdn.example.com/face.jpg');
      expect(data.baseModelUrl, 'https://cdn.example.com/base-model.jpg');
      expect(data.baseModelFreeAvailable, false);
      expect(data.baseModelInputsVersion, 'v-abc');
    });

    test('tolerates missing reference/base-model urls (all null)', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({'name': 'Jason'})),
      );

      final data = await http.runWithClient(
        () => ProfileService().getMyProfileData(),
        () => client,
      );

      expect(data.bodyRefUrl, isNull);
      expect(data.faceRefUrl, isNull);
      expect(data.baseModelUrl, isNull);
      expect(data.baseModelInputsVersion, isNull);
      // A backend without the field never offers a free generation.
      expect(data.baseModelFreeAvailable, false);
    });
  });

  group('body/face reference reads', () {
    test('getBodyRef and getFaceReference both read from the profile root, '
        'not their own dedicated URLs', () async {
      final urls = <String>[];
      final client = MockClient((request) async {
        urls.add(request.url.toString());
        return _jsonResponse(
          _envelope({
            'body_reference_object_url': 'https://cdn.example.com/body.jpg',
            'face_reference_object_url': 'https://cdn.example.com/face.jpg',
          }),
        );
      });

      final bodyUrl = await http.runWithClient(
        () => ProfileService().getBodyRef(),
        () => client,
      );
      final faceUrl = await http.runWithClient(
        () => ProfileService().getFaceReference(),
        () => client,
      );

      expect(bodyUrl, 'https://cdn.example.com/body.jpg');
      expect(faceUrl, 'https://cdn.example.com/face.jpg');
      expect(urls, [_base, _base]);
    });

    test('getBaseModel re-signs from the profile root too', () async {
      final urls = <String>[];
      final client = MockClient((request) async {
        urls.add(request.url.toString());
        return _jsonResponse(
          _envelope({
            'base_model_object_url': 'https://cdn.example.com/base-model.jpg',
          }),
        );
      });

      final url = await http.runWithClient(
        () => ProfileService().getBaseModel(),
        () => client,
      );

      expect(url, 'https://cdn.example.com/base-model.jpg');
      expect(urls, [_base]);
    });

    test('getBodyRef returns null on a 404', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope(null), status: 404),
      );
      final url = await http.runWithClient(
        () => ProfileService().getBodyRef(),
        () => client,
      );
      expect(url, isNull);
    });
  });

  group('getMyStyleProfile', () {
    test('parses the items list into StyleProfileItems', () async {
      final client = MockClient(
        (request) async => _jsonResponse(
          _envelope({
            'items': [
              {'style': 'minimal', 'count': 5},
              {'style': 'streetwear', 'count': 2},
            ],
          }),
        ),
      );

      final items = await http.runWithClient(
        () => ProfileService().getMyStyleProfile(),
        () => client,
      );

      expect(items, hasLength(2));
      expect(items[0].count, 5);
    });

    test(
      'returns an empty list rather than throwing when items is missing',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse(_envelope({})),
        );

        final items = await http.runWithClient(
          () => ProfileService().getMyStyleProfile(),
          () => client,
        );
        expect(items, isEmpty);
      },
    );
  });

  group('getMyStyleTaste', () {
    test('GETs style_taste and parses a typed StyleTasteProfile', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'status': 'ready',
            'summary': 'Balanced, colour-confident.',
            'style_balance': {'score': 0.7, 'confidence': 0.9, 'insight': 'x'},
            'color_pairing': {'score': 0.4, 'confidence': 0.6},
          }),
        );
      });

      final profile = await http.runWithClient(
        () => ProfileService().getMyStyleTaste(),
        () => client,
      );

      expect(captured.url.toString(), '$_base/style_taste');
      expect(profile.status, 'ready');
      expect(profile.summary, 'Balanced, colour-confident.');
      expect(profile.preferences, hasLength(2));
      expect(profile.preferences.first.score, 0.7);
    });

    test('defaults status to "learning" on an empty response', () async {
      final client = MockClient(
        (request) async => _jsonResponse(_envelope({})),
      );

      final profile = await http.runWithClient(
        () => ProfileService().getMyStyleTaste(),
        () => client,
      );
      expect(profile.status, 'learning');
      expect(profile.preferences, isEmpty);
    });
  });

  group('updateMyProfile', () {
    test('only sends the fields that were actually passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => ProfileService().updateMyProfile(name: 'Jason', locale: 'zh-TW'),
        () => client,
      );

      expect(captured.method, 'PATCH');
      expect(captured.url.toString(), _base);
      expect(jsonDecode(captured.body), {'name': 'Jason', 'locale': 'zh-TW'});
    });

    test('sends an empty body when nothing is passed', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => ProfileService().updateMyProfile(),
        () => client,
      );

      expect(jsonDecode(captured.body), {});
    });

    test('sends location coordinates under their wire keys', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'location': 'Seoul, South Korea',
            'location_latitude': 37.5665,
            'location_longitude': 126.978,
          }),
        );
      });

      final profile = await http.runWithClient(
        () => ProfileService().updateMyProfile(
          location: 'Seoul, South Korea',
          locationLatitude: 37.5665,
          locationLongitude: 126.978,
        ),
        () => client,
      );

      expect(jsonDecode(captured.body), {
        'location': 'Seoul, South Korea',
        'location_latitude': 37.5665,
        'location_longitude': 126.978,
      });
      expect(profile.locationLatitude, 37.5665);
      expect(profile.locationLongitude, 126.978);
    });

    test('sends temperatureOffsetC under its wire key', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope({}));
      });

      await http.runWithClient(
        () => ProfileService().updateMyProfile(temperatureOffsetC: -2),
        () => client,
      );

      expect(jsonDecode(captured.body), {'temperature_offset_c': -2});
    });
  });
}

Future<File> _writeTempJpeg() async {
  final file = File(
    '${Directory.systemTemp.path}/profile_service_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );
  await file.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
  return file;
}
