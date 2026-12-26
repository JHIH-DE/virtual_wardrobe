import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uwearis/core/config/app_config.dart';
import 'package:uwearis/core/services/match_look_service.dart';
import 'package:uwearis/core/utils/idempotency_key.dart';

import '../helpers/fake_auth.dart';

const _base = '${AppConfig.baseUrl}${AppConfig.apiPath}/match_look';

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

Future<File> _writeTempJpeg() async {
  final file = File(
    '${Directory.systemTemp.path}/match_look_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
  );
  await file.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
  return file;
}

void main() {
  setUp(setUpFakeAuth);

  group('uploadReference', () {
    test(
      'inits the upload, PUTs the file, then POSTs the object_name',
      () async {
        final tempFile = await _writeTempJpeg();
        addTearDown(() => tempFile.delete());

        final requestedUrls = <String>[];
        final client = MockClient((request) async {
          requestedUrls.add('${request.method} ${request.url}');
          if (request.url.path.endsWith('/reference/init-upload')) {
            return _jsonResponse(
              _envelope({
                'upload_url': 'https://upload.example.com/signed',
                'object_name': 'refs/1.jpg',
              }),
            );
          }
          if (request.url.toString() == 'https://upload.example.com/signed') {
            return http.Response('', 200);
          }
          // POST /reference (the analyze call)
          return _jsonResponse(_envelope(null));
        });

        await http.runWithClient(
          () => MatchLookService().uploadReference(
            MatchLookOperation(tempFile.path),
          ),
          () => client,
        );

        expect(requestedUrls, [
          'POST $_base/reference/init-upload',
          'PUT https://upload.example.com/signed',
          'POST $_base/reference',
        ]);
      },
    );
  });

  group('matchLook', () {
    test('POSTs with no body and parses the MatchALookResult', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(
          _envelope({
            'reference_id': 5,
            'roles': [
              {'role': 'top', 'match_status': 'strong_match'},
            ],
            'garments': [],
          }),
        );
      });

      final result = await http.runWithClient(
        () => MatchLookService().matchLook(MatchLookOperation('look.jpg')),
        () => client,
      );

      expect(captured.method, 'POST');
      expect(captured.url.toString(), '$_base/match');
      expect(result.referenceId, 5);
      expect(result.roles, hasLength(1));
    });

    test(
      'throws MatchLookException carrying the backend error_code on failure',
      () async {
        final client = MockClient(
          (request) async => _jsonResponse({
            'success': false,
            'message': 'No person detected in the photo.',
            'data': null,
            'error_code': 'NO_PERSON_DETECTED',
          }, status: 400),
        );

        await expectLater(
          http.runWithClient(
            () => MatchLookService().matchLook(MatchLookOperation('look.jpg')),
            () => client,
          ),
          throwsA(
            isA<MatchLookException>()
                .having((e) => e.errorCode, 'errorCode', 'NO_PERSON_DETECTED')
                .having(
                  (e) => e.message,
                  'message',
                  'No person detected in the photo.',
                ),
          ),
        );
      },
    );

    test('an unreadable 2xx may follow the charge: outcome unknown', () async {
      final client = MockClient(
        (request) async => http.Response('not json', 200),
      );

      await expectLater(
        http.runWithClient(
          () => MatchLookService().matchLook(MatchLookOperation('look.jpg')),
          () => client,
        ),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
    });
  });

  group('removeReference', () {
    test('DELETEs the reference path', () async {
      late http.Request captured;
      final client = MockClient((request) async {
        captured = request;
        return _jsonResponse(_envelope(null));
      });

      await http.runWithClient(
        () => MatchLookService().removeReference(),
        () => client,
      );

      expect(captured.method, 'DELETE');
      expect(captured.url.toString(), '$_base/reference');
    });

    test('treats a 404 as success rather than throwing', () async {
      final client = MockClient((request) async => http.Response('', 404));

      await http.runWithClient(
        () => MatchLookService().removeReference(),
        () => client,
      );
      // No exception means the 404-tolerance path was taken.
    });

    // deleteIdempotent routes failures through MatchLookService's _decode.
    test('a 500 still surfaces a MatchLookException', () async {
      final client = MockClient(
        (request) async => _jsonResponse({
          'error_code': 'INTERNAL_SERVER_ERROR',
          'message': 'boom',
        }, status: 500),
      );

      await expectLater(
        http.runWithClient(
          () => MatchLookService().removeReference(),
          () => client,
        ),
        throwsA(isA<MatchLookException>()),
      );
    });
  });

  group('Idempotency-Key', () {
    late DateTime clock;
    late List<http.Request> sent;
    late File photo;

    http.Response error(String? code, int status) => _jsonResponse({
      'success': false,
      'message': 'm',
      'data': null,
      'error_code': code,
    }, status: status);
    final referenceRunning = error('MATCH_LOOK_REFERENCE_IN_PROGRESS', 409);
    final matchRunning = error('MATCH_LOOK_MATCH_IN_PROGRESS', 409);
    final matched = _jsonResponse(
      _envelope({'reference_id': 5, 'roles': <Object?>[], 'garments': []}),
    );

    setUp(() async {
      clock = DateTime(2026, 12, 22, 10);
      sent = [];
      MatchLookService.now = () => clock;
      MatchLookService.sleep = (d) async => clock = clock.add(d);
      MatchLookService.random = Random(1);
      photo = await _writeTempJpeg();
    });
    tearDown(() async {
      MatchLookService.now = DateTime.now;
      MatchLookService.sleep = Future<void>.delayed;
      await photo.delete();
    });

    /// Init and PUT always succeed; `/reference` and `/match` serve their
    /// replies in order (a thrown one is thrown), the last one repeating.
    Future<T> run<T>(
      Future<T> Function() body, {
      List<Object> reference = const [],
      List<Object> match = const [],
    }) {
      var r = 0, m = 0;
      final client = MockClient((request) async {
        sent.add(request);
        final path = request.url.path;
        if (path.endsWith('/reference/init-upload')) {
          return _jsonResponse(
            _envelope({
              'upload_url': 'https://upload.example.com/signed',
              'object_name': 'refs/${sent.length}.jpg',
            }),
          );
        }
        if (request.method == 'PUT') return http.Response('', 200);
        final replies = path.endsWith('/reference') ? reference : match;
        final i = path.endsWith('/reference') ? r++ : m++;
        final reply = replies[min(i, replies.length - 1)];
        if (reply is Exception) throw reply;
        return reply as http.Response;
      });
      return http.runWithClient(body, () => client);
    }

    Iterable<http.Request> posts(String suffix) =>
        sent.where((r) => r.method == 'POST' && r.url.path.endsWith(suffix));
    String keyOf(http.Request r) => r.headers['Idempotency-Key']!;

    test('the reference and the match are two tasks with their own keys, '
        'a 409 IN_PROGRESS is resent with the same key and body', () async {
      final op = MatchLookOperation(photo.path);
      await run(
        () async {
          await MatchLookService().uploadReference(op);
          await MatchLookService().matchLook(op);
        },
        reference: [referenceRunning, _jsonResponse(_envelope(null))],
        match: [matchRunning, matchRunning, matched],
      );
      final refs = posts('/reference').toList();
      final matches = posts('/match').toList();
      expect(refs, hasLength(2));
      expect(refs.map(keyOf).toSet(), {op.referenceKey});
      expect(refs.map((r) => r.body).toSet(), hasLength(1));
      expect(matches, hasLength(3));
      expect(matches.map(keyOf).toSet(), {op.matchKey});
      expect(op.matchKey, isNot(op.referenceKey));
    });

    test('a lost reference reply is unknown before keys are known to be '
        'honoured; the retry of the same operation re-uploads nothing and '
        'resends the same key and object', () async {
      final op = MatchLookOperation(photo.path);
      await expectLater(
        run(
          () => MatchLookService().uploadReference(op),
          reference: [http.ClientException('reset')],
        ),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      expect(posts('/reference'), hasLength(1));
      await run(
        () async {
          await MatchLookService().uploadReference(op);
          await MatchLookService().matchLook(op);
        },
        reference: [_jsonResponse(_envelope(null))],
        match: [matched],
      );
      final refs = posts('/reference').toList();
      expect(refs, hasLength(2));
      expect(keyOf(refs[1]), keyOf(refs[0]));
      expect(refs[1].body, refs[0].body);
      expect(posts('/reference/init-upload'), hasLength(1));
      expect(sent.where((r) => r.method == 'PUT'), hasLength(1));
    });

    test('a lost match reply after a 409 is resent; a lost one with no 409 '
        'leaves the match unknown and its retry skips the finished '
        'reference', () async {
      final op = MatchLookOperation(photo.path);
      await expectLater(
        run(
          () async {
            await MatchLookService().uploadReference(op);
            await MatchLookService().matchLook(op);
          },
          reference: [_jsonResponse(_envelope(null))],
          match: [error(null, 504)],
        ),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      await run(() async {
        await MatchLookService().uploadReference(op);
        await MatchLookService().matchLook(op);
      }, match: [matchRunning, TimeoutException('slow'), matched]);
      expect(posts('/reference'), hasLength(1));
      final matches = posts('/match').toList();
      expect(matches, hasLength(4));
      expect(matches.map(keyOf).toSet(), {op.matchKey});
    });

    test('still running when the wait budget ends: unknown, nothing sent '
        'after it', () async {
      final op = MatchLookOperation(photo.path);
      final started = clock;
      await expectLater(
        run(() => MatchLookService().matchLook(op), match: [matchRunning]),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      expect(
        clock.difference(started),
        lessThanOrEqualTo(MatchLookService.waitBudget),
      );
      expect(posts('/match').map(keyOf).toSet(), {op.matchKey});
    });

    for (final (code, status) in [
      ('AI_GENERATION_FAILED', 500),
      ('MATCH_LOOK_MATCH_TIMED_OUT', 504),
      ('MATCH_LOOK_MATCH_EXPIRED', 504),
      ('IDEMPOTENCY_KEY_REUSED', 409),
      ('INSUFFICIENT_POINTS', 402),
      ('INSUFFICIENT_WARDROBE_DATA', 422),
    ]) {
      test('$code is a definite answer: thrown once, not resent', () async {
        await expectLater(
          run(
            () => MatchLookService().matchLook(MatchLookOperation(photo.path)),
            match: [error(code, status)],
          ),
          throwsA(
            isA<MatchLookException>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having(MatchLookService.isAnswer, 'isAnswer', isTrue),
          ),
        );
        expect(posts('/match'), hasLength(1));
      });
    }

    test('a bare gateway error is not a definite answer', () {
      expect(
        MatchLookService.isAnswer(
          const MatchLookException(null, 'x', statusCode: 502),
        ),
        isFalse,
      );
      expect(
        MatchLookService.isAnswer(
          const MatchLookException(null, 'x', statusCode: 200),
        ),
        isFalse,
      );
    });

    test('two operations never share a key', () {
      final a = MatchLookOperation(photo.path);
      final b = MatchLookOperation(photo.path);
      expect({
        a.referenceKey,
        a.matchKey,
        b.referenceKey,
        b.matchKey,
      }, hasLength(4));
    });
  });

  group('kept across a relaunch', () {
    late List<http.Request> sent;
    late File photo;
    final referenced = _jsonResponse(_envelope(null));
    final matched = _jsonResponse(
      _envelope({'reference_id': 5, 'roles': <Object?>[], 'garments': []}),
    );

    void signIn(String userId) {
      String part(Object json) =>
          base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
      setUpFakeAuth(
        accessToken: '${part({'alg': 'none'})}.${part({'sub': userId})}.sig',
      );
    }

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      signIn('7');
      sent = [];
      MatchLookService.sleep = (_) async {};
      photo = await _writeTempJpeg();
    });
    tearDown(() async {
      MatchLookService.sleep = Future<void>.delayed;
      await photo.delete();
    });

    Future<T> run<T>(
      Future<T> Function() body, {
      Object reference = const _NoReply(),
      Object match = const _NoReply(),
    }) {
      final client = MockClient((request) async {
        sent.add(request);
        final path = request.url.path;
        if (path.endsWith('/reference/init-upload')) {
          return _jsonResponse(
            _envelope({
              'upload_url': 'https://upload.example.com/signed',
              'object_name': 'users/7/match-look/upload-1.jpg',
            }),
          );
        }
        if (request.method == 'PUT') return http.Response('', 200);
        final reply = path.endsWith('/reference') ? reference : match;
        if (reply is Exception) throw reply;
        return reply as http.Response;
      });
      return http.runWithClient(body, () => client);
    }

    Iterable<http.Request> posts(String suffix) =>
        sent.where((r) => r.method == 'POST' && r.url.path.endsWith(suffix));
    String keyOf(http.Request r) => r.headers['Idempotency-Key']!;
    final lost = http.ClientException('reset');

    test('a finished reference is not sent (or charged) again; the match '
        'resumes under its key', () async {
      final op = await MatchLookOperation.forPhoto(photo.path);
      await expectLater(
        run(
          () async {
            await MatchLookService().uploadReference(op);
            await MatchLookService().matchLook(op);
          },
          reference: referenced,
          match: lost,
        ),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      sent.clear();
      final resumed = await MatchLookOperation.forPhoto(photo.path);
      await run(() async {
        await MatchLookService().uploadReference(resumed);
        await MatchLookService().matchLook(resumed);
      }, match: matched);
      expect(posts('/reference'), isEmpty);
      expect(posts('/reference/init-upload'), isEmpty);
      expect(posts('/match').map(keyOf).single, op.matchKey);
    });

    test('an answer to the match keeps the paid reference: the retry sends '
        'only a match, under a new key', () async {
      final refused = _jsonResponse({
        'success': false,
        'message': 'not enough',
        'error_code': 'INSUFFICIENT_POINTS',
        'data': null,
      }, status: 402);
      final op = await MatchLookOperation.forPhoto(photo.path);
      MatchLookException? answer;
      try {
        await run(
          () async {
            await MatchLookService().uploadReference(op);
            await MatchLookService().matchLook(op);
          },
          reference: referenced,
          match: refused,
        );
      } on MatchLookException catch (e) {
        answer = e;
      }
      final firstMatchKey = keyOf(posts('/match').single);
      expect(await op.settleAnswer(answer!), isFalse);
      sent.clear();

      final resumed = await MatchLookOperation.forPhoto(photo.path);
      await run(() async {
        await MatchLookService().uploadReference(resumed);
        await MatchLookService().matchLook(resumed);
      }, match: matched);
      expect(posts('/reference'), isEmpty);
      expect(sent.where((r) => r.method == 'PUT'), isEmpty);
      expect(keyOf(posts('/match').single), isNot(firstMatchKey));
      expect(resumed.referenceKey, op.referenceKey);
    });

    test('removing the reference drops the kept operation: the same photo '
        'uploads its reference again', () async {
      final op = await MatchLookOperation.forPhoto(photo.path);
      await expectLater(
        run(
          () async {
            await MatchLookService().uploadReference(op);
            await MatchLookService().matchLook(op);
          },
          reference: referenced,
          match: lost,
        ),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      await run(
        () => MatchLookService().removeReference(),
        reference: _jsonResponse(_envelope(null)),
      );
      sent.clear();

      final next = await MatchLookOperation.forPhoto(photo.path);
      expect(next.referenceKey, isNot(op.referenceKey));
      await run(
        () async {
          await MatchLookService().uploadReference(next);
          await MatchLookService().matchLook(next);
        },
        reference: referenced,
        match: matched,
      );
      expect(posts('/reference'), hasLength(1));
    });

    test('an answer before the reference finished, or a reference gone, '
        'ends the whole operation', () async {
      const refused = MatchLookException('INSUFFICIENT_POINTS', 'x');
      const gone = MatchLookException('MATCH_LOOK_REFERENCE_NOT_FOUND', 'x');
      final op = await MatchLookOperation.forPhoto(photo.path);
      expect(await op.settleAnswer(refused), isTrue);
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        isNot(op.referenceKey),
      );

      final done = await MatchLookOperation.forPhoto(photo.path);
      await run(
        () => MatchLookService().uploadReference(done),
        reference: referenced,
      );
      expect(await done.settleAnswer(gone), isTrue);
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        isNot(done.referenceKey),
      );
    });

    test('an uploaded photo whose reference outcome is unknown is not '
        'uploaded again: same key, same object', () async {
      final op = await MatchLookOperation.forPhoto(photo.path);
      await expectLater(
        run(() => MatchLookService().uploadReference(op), reference: lost),
        throwsA(isA<MatchLookOutcomeUnknown>()),
      );
      final first = posts('/reference').single;
      sent.clear();
      final resumed = await MatchLookOperation.forPhoto(photo.path);
      await run(
        () => MatchLookService().uploadReference(resumed),
        reference: referenced,
      );
      expect(sent.where((r) => r.method == 'PUT'), isEmpty);
      final again = posts('/reference').single;
      expect(keyOf(again), keyOf(first));
      expect(again.body, first.body);
    });

    test('another photo, another account or a forgotten operation start '
        'anew', () async {
      final op = await MatchLookOperation.forPhoto(photo.path);
      signIn('8');
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        isNot(op.referenceKey),
      );
      signIn('7');
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        op.referenceKey,
      );
      final other = await _writeTempJpeg();
      await other.writeAsBytes([0xFF, 0xD8, 0x00, 0xFF, 0xD9]);
      addTearDown(other.delete);
      final second = await MatchLookOperation.forPhoto(other.path);
      expect(second.referenceKey, isNot(op.referenceKey));
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        isNot(op.referenceKey),
        reason: 'the other photo replaced it',
      );
      final current = await MatchLookOperation.forPhoto(photo.path);
      await current.forget();
      expect(
        (await MatchLookOperation.forPhoto(photo.path)).referenceKey,
        isNot(current.referenceKey),
      );
    });

    test('a kept operation past keptKeyMaxAge is replaced whole, its '
        'finished reference too', () async {
      var clock = DateTime(2026, 12, 25, 10);
      MatchLookService.now = () => clock;
      addTearDown(() => MatchLookService.now = DateTime.now);
      final first = await MatchLookOperation.forPhoto(photo.path);
      await run(
        () => MatchLookService().uploadReference(first),
        reference: referenced,
      );
      clock = clock.add(keptKeyMaxAge - const Duration(minutes: 1));
      final within = await MatchLookOperation.forPhoto(photo.path);
      expect(within.referenceKey, first.referenceKey);
      expect(within.isExpired, isFalse);
      clock = clock.add(const Duration(minutes: 1));
      expect(within.isExpired, isTrue);
      final after = await MatchLookOperation.forPhoto(photo.path);
      expect(after.referenceKey, isNot(first.referenceKey));
      expect(after.matchKey, isNot(first.matchKey));
      // Its reference isn't done: the photo is sent and analysed again.
      sent.clear();
      await run(
        () => MatchLookService().uploadReference(after),
        reference: referenced,
      );
      expect(sent.map((r) => r.url.path), contains(endsWith('/reference')));
    });

    test('keeps only keys, the photo digest and the object name — no photo, '
        'token or URL', () async {
      final op = await MatchLookOperation.forPhoto(photo.path);
      await run(
        () => MatchLookService().uploadReference(op),
        reference: referenced,
      );
      final prefs = await SharedPreferences.getInstance();
      final kept = prefs
          .getKeys()
          .where((k) => k.startsWith('match_look_pending_'))
          .map((k) => prefs.getString(k)!)
          .single;
      final json = jsonDecode(kept) as Map<String, dynamic>;
      expect(json.keys.toSet(), {
        'photo',
        'reference_key',
        'match_key',
        'made_at',
        'object_name',
        'reference_done',
      });
      expect(json['photo'], matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(kept, isNot(contains('http')));
      expect(kept, isNot(contains('signed')));
    });

    test('a missing upload is a definite answer', () {
      expect(
        MatchLookService.isAnswer(
          const MatchLookException('FILE_NOT_FOUND', 'x', statusCode: 404),
        ),
        isTrue,
      );
    });
  });
}

class _NoReply {
  const _NoReply();
}
