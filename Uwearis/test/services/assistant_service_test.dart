import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/assistant_service.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/data/assistant.dart';

import '../helpers/fake_auth.dart';
import '../helpers/mock_http.dart';

String _sse(String event, Map<String, Object?> data) =>
    'event: $event\ndata: ${jsonEncode(data)}\n\n';

final _start = _sse('message_start', {
  'conversation_id': 1,
  'user_message_id': 10,
  'message_id': 11,
  'points_charged': 0,
  'free_left_today': 9,
  'replay': false,
});

final _end = _sse('message_end', {
  'message_id': 11,
  'status': 'complete',
  'points_charged': 0,
  'free_left_today': 9,
});

http.StreamedResponse _streamOf(Stream<String> parts) => http.StreamedResponse(
  parts.map(utf8.encode),
  200,
  headers: {'content-type': 'text/event-stream'},
);

http.StreamedResponse _jsonStreamed(Object body, int status) =>
    http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      status,
      headers: {'content-type': 'application/json'},
    );

Map<String, Object?> _apiError(String code) => {
  'success': false,
  'message': 'backend detail',
  'data': null,
  'error_code': code,
};

bool _isRefresh(http.BaseRequest r) => r.url.path.endsWith('/auth/refresh');

Stream<AssistantStreamEvent> _send({
  double? lat,
  double? lon,
  String? tz,
  List<AssistantAttachment> attachments = const [],
}) => AssistantService().sendMessage(
  conversationId: 1,
  text: '我有幾件黑色上衣？',
  clientMessageId: 'client-message-1',
  attachments: attachments,
  timezone: tz,
  latitude: lat,
  longitude: lon,
);

class _TestService with BaseService {}

void main() {
  setUp(setUpFakeAuth);

  group('sendMessage', () {
    test('posts the message as an event-stream request and yields the reply '
        'in order, stopping at message_end', () async {
      late http.Request sent;
      final events = await http.runWithClient(
        () => _send(lat: 25.0339, lon: 121.5645, tz: 'Asia/Taipei').toList(),
        () => MockClient.streaming((request, body) async {
          sent = request as http.Request;
          return _streamOf(
            Stream.fromIterable([
              ': ping\n\n',
              _start,
              _sse('tool_status', {'tool': 'search', 'label': '正在查衣櫃…'}),
              _sse('text_delta', {'text': '你有 '}),
              _sse('card', {'type': 'poll'}),
              _sse('card', {
                'type': 'navigate',
                'screen': 'closet',
                'params': {},
              }),
              _sse('text_delta', {'text': '3 件'}),
              _end,
              _sse('text_delta', {'text': 'after the end'}),
            ]),
          );
        }),
      );

      expect(sent.method, 'POST');
      expect(sent.url.path, endsWith('/assistant/conversations/1/messages'));
      expect(sent.headers['Accept'], 'text/event-stream');
      expect(sent.headers['Authorization'], 'Bearer fake-access-token');
      expect(jsonDecode(sent.body), {
        'text': '我有幾件黑色上衣？',
        'client_message_id': 'client-message-1',
        'timezone': 'Asia/Taipei',
        'latitude': 25.03,
        'longitude': 121.56,
      });
      expect(events.map((e) => e.runtimeType), [
        AssistantMessageStart,
        AssistantToolStatus,
        AssistantTextDelta,
        AssistantCardEvent,
        AssistantTextDelta,
        AssistantMessageEnd,
      ]);
    });

    test('attachments go out as type and id only', () async {
      late http.Request sent;
      await http.runWithClient(
        () => _send(
          attachments: const [
            AssistantGarmentAttachment(AssistantGarment(id: 12, name: 'Tee')),
            AssistantOutfitAttachment(AssistantOutfit(id: 410, groupId: 88)),
          ],
        ).toList(),
        () => MockClient.streaming((request, body) async {
          sent = request as http.Request;
          return _streamOf(Stream.fromIterable([_start, _end]));
        }),
      );
      expect((jsonDecode(sent.body) as Map)['attachments'], [
        {'type': 'garment', 'id': 12},
        {'type': 'outfit', 'id': 410},
      ]);
    });

    test('sends no position unless both coordinates are known', () async {
      late http.Request sent;
      await http.runWithClient(
        () => _send(lat: 25.03).toList(),
        () => MockClient.streaming((request, body) async {
          sent = request as http.Request;
          return _streamOf(Stream.fromIterable([_start, _end]));
        }),
      );
      expect(jsonDecode(sent.body), {
        'text': '我有幾件黑色上衣？',
        'client_message_id': 'client-message-1',
      });
    });

    test(
      'an error before the stream is an ApiException with its code',
      () async {
        final result = http.runWithClient(
          () => _send().toList(),
          () => MockClient.streaming(
            (request, body) async =>
                _jsonStreamed(_apiError('ASSISTANT_REPLY_IN_PROGRESS'), 409),
          ),
        );
        await expectLater(
          result,
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 409)
                .having(
                  (e) => e.errorCode,
                  'errorCode',
                  'ASSISTANT_REPLY_IN_PROGRESS',
                ),
          ),
        );
      },
    );

    test('a 401 refreshes once and resends the same message with the new '
        'token', () async {
      final sends = <http.Request>[];
      final events = await http.runWithClient(
        () => _send().toList(),
        () => MockClient.streaming((request, body) async {
          if (_isRefresh(request)) {
            return _jsonStreamed(
              envelope({
                'access_token': 'new-access',
                'refresh_token': 'new-refresh',
              }),
              200,
            );
          }
          sends.add(request as http.Request);
          if (sends.length == 1) {
            return _jsonStreamed(_apiError('UNAUTHORIZED'), 401);
          }
          return _streamOf(Stream.fromIterable([_start, _end]));
        }),
      );
      expect(sends.map((r) => r.headers['Authorization']), [
        'Bearer fake-access-token',
        'Bearer new-access',
      ]);
      expect(sends[1].body, sends[0].body);
      expect(events.last, isA<AssistantMessageEnd>());
    });

    test('a body that ends before message_end is an interruption naming '
        'the reply', () async {
      final result = http.runWithClient(
        () => _send().toList(),
        () => MockClient.streaming(
          (request, body) async => _streamOf(
            Stream.fromIterable([
              _start,
              _sse('text_delta', {'text': '你'}),
            ]),
          ),
        ),
      );
      await expectLater(
        result,
        throwsA(
          isA<AssistantReplyInterruptedException>().having(
            (e) => e.messageId,
            'messageId',
            11,
          ),
        ),
      );
    });

    test('a dropped connection mid-reply is an interruption', () async {
      final parts = StreamController<String>();
      final received = <AssistantStreamEvent>[];
      final done = Completer<Object>();
      http.runWithClient(
        () => _send().listen(
          received.add,
          onError: done.complete,
          onDone: () {
            if (!done.isCompleted) done.complete('done');
          },
        ),
        () => MockClient.streaming(
          (request, body) async => _streamOf(parts.stream),
        ),
      );
      parts.add(_start);
      await pumpEventQueue();
      parts.addError(http.ClientException('Connection reset'));
      final outcome = await done.future;
      expect(received.single, isA<AssistantMessageStart>());
      expect(
        outcome,
        isA<AssistantReplyInterruptedException>().having(
          (e) => e.messageId,
          'messageId',
          11,
        ),
      );
    });

    test('cancelling the reply closes the connection', () async {
      var cancelled = false;
      final parts = StreamController<String>(onCancel: () => cancelled = true);
      late StreamSubscription<AssistantStreamEvent> sub;
      final first = Completer<void>();
      http.runWithClient(
        () => sub = _send().listen((_) {
          if (!first.isCompleted) first.complete();
        }),
        () => MockClient.streaming(
          (request, body) async => _streamOf(parts.stream),
        ),
      );
      parts.add(_start);
      await first.future;
      await sub.cancel();
      expect(cancelled, isTrue);
    });

    test('a reply that outlives its session fails with '
        'SessionChangedException', () async {
      final parts = StreamController<String>();
      final done = Completer<Object>();
      http.runWithClient(
        () => _send().listen(
          (_) {},
          onError: done.complete,
          onDone: () {
            if (!done.isCompleted) done.complete('done');
          },
        ),
        () => MockClient.streaming(
          (request, body) async => _streamOf(parts.stream),
        ),
      );
      parts.add(_start);
      await pumpEventQueue();
      await AuthStorage.clear();
      parts.add(_sse('text_delta', {'text': 'the previous account'}));
      expect(await done.future, isA<SessionChangedException>());
    });
  });

  group('withAuthStreamed', () {
    test('a body silent for longer than the idle timeout fails with '
        'TimeoutException', () async {
      final parts = StreamController<List<int>>();
      final reply = await http.runWithClient(
        () => _TestService().withAuthStreamed(
          (token) => http.Request('GET', Uri.parse('https://example.test/s')),
          idleTimeout: const Duration(milliseconds: 50),
        ),
        () => MockClient.streaming(
          (request, body) async => http.StreamedResponse(parts.stream, 200),
        ),
      );
      final chunks = <List<int>>[];
      final result = reply.body.forEach(chunks.add);
      parts.add([1]);
      await expectLater(result, throwsA(isA<TimeoutException>()));
      expect(chunks, [
        [1],
      ]);
    });

    test('a non-2xx reply is read whole for decodeMap', () async {
      final reply = await http.runWithClient(
        () => _TestService().withAuthStreamed(
          (token) => http.Request('GET', Uri.parse('https://example.test/s')),
        ),
        () => MockClient.streaming(
          (request, body) async =>
              _jsonStreamed(_apiError('FEATURE_DISABLED'), 503),
        ),
      );
      expect(reply.statusCode, 503);
      expect(
        ApiException.fromResponse(reply.error!).errorCode,
        'FEATURE_DISABLED',
      );
    });
  });

  group('actions', () {
    final action = {
      'id': 7,
      'action': 'try_on',
      'summary': '試穿',
      'points': 20,
      'status': 'succeeded',
      'expires_at': '2026-12-25T14:19:56+08:00',
      'error_code': null,
      'result': {'outfit_id': 410, 'group_id': 253, 'name': 'Weekend'},
    };

    test('confirm sends its Idempotency-Key and timezone and reads the '
        'result cards', () async {
      late http.Request sent;
      final outcome = await http.runWithClient(
        () => AssistantService().confirmAction(
          7,
          idempotencyKey: 'key-123456',
          timezone: 'Asia/Taipei',
        ),
        () => MockClient((request) async {
          sent = request;
          return jsonResponse(
            envelope({
              'action': action,
              'cards': [
                {
                  'type': 'outfits',
                  'outfits': [
                    {'id': 410, 'group_id': 253},
                  ],
                },
              ],
            }),
          );
        }),
      );
      expect(sent.url.path, endsWith('/assistant/actions/7/confirm'));
      expect(sent.headers['Idempotency-Key'], 'key-123456');
      expect(jsonDecode(sent.body), {'timezone': 'Asia/Taipei'});
      expect(outcome.action.status, AssistantActionStatus.succeeded);
      expect(outcome.action.result?['outfit_id'], 410);
      expect(outcome.cards.single, isA<AssistantOutfitsCard>());
    });

    test('an expired proposal is an ApiException with its code', () async {
      final result = http.runWithClient(
        () => AssistantService().confirmAction(7, idempotencyKey: 'key-123456'),
        () => MockClient(
          (request) async =>
              jsonResponse(_apiError('ASSISTANT_ACTION_EXPIRED'), status: 410),
        ),
      );
      await expectLater(
        result,
        throwsA(
          isA<ApiException>().having(
            (e) => e.errorCode,
            'errorCode',
            'ASSISTANT_ACTION_EXPIRED',
          ),
        ),
      );
    });

    test('cancel reads the cancelled action', () async {
      final outcome = await http.runWithClient(
        () => AssistantService().cancelAction(7),
        () => MockClient(
          (request) async => jsonResponse(
            envelope({
              'action': {...action, 'status': 'cancelled', 'result': null},
              'cards': [],
            }),
          ),
        ),
      );
      expect(outcome.action.status, AssistantActionStatus.cancelled);
    });
  });

  group('conversations', () {
    test('getMessages pages with before_id and limit', () async {
      late Uri sent;
      final page = await http.runWithClient(
        () => AssistantService().getMessages(1, beforeId: 19, limit: 20),
        () => MockClient((request) async {
          sent = request.url;
          return jsonResponse(
            envelope({
              'items': [
                {'id': 18, 'role': 'model', 'text': 'hi', 'status': 'complete'},
              ],
              'has_more': false,
            }),
          );
        }),
      );
      expect(sent.path, endsWith('/assistant/conversations/1/messages'));
      expect(sent.queryParameters, {'limit': '20', 'before_id': '19'});
      expect(page.items.single.id, 18);
      expect(page.hasMore, isFalse);
    });

    test('deleting a conversation that is already gone succeeds; any other '
        '404 fails', () async {
      await http.runWithClient(
        () => AssistantService().deleteConversation(1),
        () => MockClient(
          (request) async => jsonResponse(
            _apiError('ASSISTANT_CONVERSATION_NOT_FOUND'),
            status: 404,
          ),
        ),
      );
      final other = http.runWithClient(
        () => AssistantService().deleteConversation(1),
        () => MockClient(
          (request) async => jsonResponse({'detail': 'Not Found'}, status: 404),
        ),
      );
      await expectLater(other, throwsA(isA<ApiException>()));
    });

    test('createConversation reads the new conversation', () async {
      final conversation = await http.runWithClient(
        () => AssistantService().createConversation(),
        () => MockClient(
          (request) async => jsonResponse(
            envelope({
              'id': 5,
              'title': null,
              'created_at': '2026-12-26T10:00:00+08:00',
              'updated_at': '2026-12-26T10:00:00+08:00',
            }),
          ),
        ),
      );
      expect(conversation.id, 5);
      expect(conversation.title, isNull);
    });
  });

  group('getSuggestions', () {
    late http.Request sent;

    Future<AssistantSuggestions> read({
      List<AssistantAttachment> attachments = const [],
      AssistantSuggestionWeather? weather,
      Object? suggestions = const [],
      Object? imagesPending,
    }) => http.runWithClient(
      () => AssistantService().getSuggestions(
        attachments: attachments,
        timezone: 'Asia/Taipei',
        weather: weather,
        latitude: 25.0339,
        longitude: 121.5645,
      ),
      () => MockClient((request) async {
        sent = request;
        return jsonResponse(
          envelope({
            'suggestions': suggestions,
            'images_pending': ?imagesPending,
          }),
        );
      }),
    );

    test('sends the weather instead of the position', () async {
      await read(weather: (place: '台北市', minC: 14.2, maxC: 21.6));
      expect(sent.method, 'POST');
      expect(sent.url.path, endsWith('/assistant/suggestions'));
      expect(jsonDecode(sent.body), {
        'timezone': 'Asia/Taipei',
        'weather': {'place': '台北市', 'min_c': 14.2, 'max_c': 21.6},
      });
    });

    test('without weather sends the rounded position', () async {
      await read();
      expect(jsonDecode(sent.body), {
        'timezone': 'Asia/Taipei',
        'latitude': 25.03,
        'longitude': 121.56,
      });
    });

    test('a place name the backend would refuse is left out', () async {
      await read(weather: (place: 'x' * 101, minC: 1, maxC: 2));
      expect((jsonDecode(sent.body) as Map)['weather'], {
        'place': null,
        'min_c': 1,
        'max_c': 2,
      });
    });

    test('an uploaded photo goes by its id; one not uploaded yet counts under '
        'an id of its own', () async {
      await read(
        attachments: const [
          AssistantGarmentAttachment(AssistantGarment(id: 12)),
          AssistantPhotoAttachment.uploaded(id: 7, path: '/c.jpg'),
          AssistantPhotoAttachment('/a.jpg'),
          AssistantPhotoAttachment('/b.jpg'),
        ],
      );
      expect((jsonDecode(sent.body) as Map)['attachments'], [
        {'type': 'garment', 'id': 12},
        {'type': 'image', 'id': 7},
        {'type': 'image', 'id': 0x7FFFFFFF - 2},
        {'type': 'image', 'id': 0x7FFFFFFF - 3},
      ]);
    });

    test('says whether a photo is still being looked at; an older backend '
        "doesn't", () async {
      expect((await read(imagesPending: true)).imagesPending, isTrue);
      expect((await read(imagesPending: false)).imagesPending, isFalse);
      expect((await read()).imagesPending, isFalse);
    });

    test(
      'keeps an unknown kind, skips one without text, at most four',
      () async {
        final (items: suggestions, imagesPending: _) = await read(
          suggestions: [
            {'kind': 'today_outfit', 'text': 'Q1'},
            {'kind': 'horoscope', 'text': 'Q2'},
            {'kind': 'new_outfit', 'text': ''},
            {'kind': 'new_outfit', 'text': 'Q3'},
            {'kind': 'closet_gaps', 'text': 'Q4'},
            {'kind': 'closet_gaps', 'text': 'Q5'},
          ],
        );
        expect(suggestions.map((s) => s.text), ['Q1', 'Q2', 'Q3', 'Q4']);
        expect(suggestions.first.kind, AssistantSuggestionKind.todayOutfit);
        expect(suggestions[1].kind, isNull);
      },
    );
  });
}
