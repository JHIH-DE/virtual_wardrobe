import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/core/providers/outfits_provider.dart';
import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/assistant_service.dart';
import 'package:uwearis/core/services/base_service.dart';
import 'package:uwearis/core/services/auth_storage.dart';
import 'package:uwearis/data/assistant.dart';

import '../helpers/assistant_fakes.dart';
import '../helpers/seeded_notifiers.dart';

void main() {
  late FakeAssistantService fake;
  late ProviderContainer container;

  AssistantChatState read() => container.read(assistantChatProvider);
  AssistantChatNotifier notifier() =>
      container.read(assistantChatProvider.notifier);

  setUp(() {
    fake = FakeAssistantService();
    AssistantChatNotifier.service = () => fake;
    AssistantChatNotifier.readDeviceContext = () async =>
        (timezone: 'Asia/Taipei', latitude: null, longitude: null);
    AssistantChatNotifier.busyRetryDelay = Duration.zero;
    AssistantChatNotifier.resyncDelay = Duration.zero;
    AssistantChatNotifier.actionPollInterval = Duration.zero;
    container = ProviderContainer();
    addTearDown(container.dispose);
  });

  group('loading', () {
    test('opens the most recently active conversation, oldest message '
        'first', () async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user),
        assistantMessage(2, AssistantRole.model),
      ];
      await notifier().ensureLoaded();
      expect(read().loaded, isTrue);
      expect(read().conversationId, 5);
      expect(read().messages.map((m) => m.id), [1, 2]);
    });

    test('without any conversation it is loaded and empty', () async {
      await notifier().ensureLoaded();
      expect(read().loaded, isTrue);
      expect(read().conversationId, isNull);
      expect(read().isEmpty, isTrue);
    });

    test('older messages are read before the oldest one shown and put '
        'first', () async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        for (var i = 1; i <= 35; i++)
          assistantMessage(
            i,
            i.isOdd ? AssistantRole.user : AssistantRole.model,
          ),
      ];
      await notifier().ensureLoaded();
      expect(read().messages.first.id, 6);
      expect(read().hasOlder, isTrue);
      await notifier().loadOlderMessages();
      expect(fake.messageReads.last.beforeId, 6);
      expect(read().messages.map((m) => m.id), [
        for (var i = 1; i <= 35; i++) i,
      ]);
      expect(read().hasOlder, isFalse);
    });
  });

  group('sendMessage', () {
    test('creates the conversation on the first message and streams the '
        'reply into place', () async {
      final events = StreamController<AssistantStreamEvent>();
      fake.onSend = (_, _) => events.stream;
      await notifier().ensureLoaded();

      final sent = notifier().sendMessage('  我有幾件黑色上衣？ ');
      await pumpEventQueue();
      expect(read().replying, isTrue);
      expect(read().messages.single.text, '我有幾件黑色上衣？');
      expect(read().messages.single.id, isNegative);
      expect(fake.created, [100]);
      expect(fake.sends.single.conversationId, 100);

      events.add(assistantStart);
      events.add(const AssistantToolStatus(label: '正在查衣櫃…'));
      await pumpEventQueue();
      expect(read().messages.map((m) => m.id), [10, 11]);
      expect(read().toolStatus, '正在查衣櫃…');
      expect(read().freeLeftToday, 9);

      events.add(const AssistantTextDelta('你有 '));
      events.add(const AssistantTextDelta('3 件'));
      events.add(
        const AssistantCardEvent(
          AssistantNavigateCard(screen: AssistantScreen.closet),
        ),
      );
      events.add(
        const AssistantMessageEnd(
          messageId: 11,
          status: AssistantMessageStatus.complete,
          freeLeftToday: 8,
        ),
      );
      await events.close();
      await sent;

      final reply = read().messages.last;
      expect(reply.text, '你有 3 件');
      expect(reply.cards.single, isA<AssistantNavigateCard>());
      expect(reply.status, AssistantMessageStatus.complete);
      expect(reply.replyToMessageId, 10);
      expect(read().messages.first.status, AssistantMessageStatus.complete);
      expect(read().toolStatus, isNull);
      expect(read().replying, isFalse);
      expect(read().freeLeftToday, 8);
    });

    group('photos', () {
      const first = AssistantPhotoAttachment('/tmp/a.jpg');
      const second = AssistantPhotoAttachment('/tmp/b.jpg');

      setUp(() {
        fake.onSend = (_, _) =>
            Stream.fromIterable(const [assistantStart, assistantEnd]);
      });

      test('are uploaded before the message, which carries their ids in '
          'order', () async {
        await notifier().ensureLoaded();
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [
            first,
            AssistantGarmentAttachment(AssistantGarment(id: 12)),
            second,
          ],
        );
        expect(read().messages.single.attachments.first, first);
        expect(read().replying, isTrue);
        await sending;
        expect(fake.uploads, ['/tmp/a.jpg', '/tmp/b.jpg']);
        expect(fake.sentAttachments.single.map((a) => a.toJson()), [
          {'type': 'image', 'id': 1},
          {'type': 'garment', 'id': 12},
          {'type': 'image', 'id': 2},
        ]);
      });

      test('one that fails stops the message; Retry uploads only that '
          'one', () async {
        fake.onUpload = (n, path) async => n == 2
            ? throw Exception('PUT failed')
            : AssistantPhotoAttachment.uploaded(id: n, path: path);
        await notifier().ensureLoaded();
        await notifier().sendMessage(
          'Which one?',
          attachments: const [first, second],
        );
        expect(fake.sends, isEmpty);
        expect(fake.created, isEmpty);
        final failed = read().messages.single;
        expect(failed.status, AssistantMessageStatus.failed);
        expect(notifier().canResendAttachments(failed), isTrue);

        await notifier().retryMessage(failed);
        expect(fake.uploads, ['/tmp/a.jpg', '/tmp/b.jpg', '/tmp/b.jpg']);
        expect(fake.sentAttachments.single.map((a) => a.toJson()?['id']), [
          1,
          3,
        ]);
      });

      test('are uploaded one at a time', () async {
        final uploads = [
          Completer<AssistantPhotoAttachment>(),
          Completer<AssistantPhotoAttachment>(),
        ];
        fake.onUpload = (n, _) => uploads[n - 1].future;
        await notifier().ensureLoaded();
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first, second],
        );
        await pumpEventQueue();
        expect(fake.uploads, ['/tmp/a.jpg']);
        uploads[0].complete(const AssistantPhotoAttachment.uploaded(id: 1));
        await pumpEventQueue();
        expect(fake.uploads, ['/tmp/a.jpg', '/tmp/b.jpg']);
        uploads[1].complete(const AssistantPhotoAttachment.uploaded(id: 2));
        await sending;
        expect(fake.sends, hasLength(1));
      });

      test(
        'one already on its way is waited for, not uploaded twice',
        () async {
          final upload = Completer<AssistantPhotoAttachment>();
          fake.onUpload = (_, _) => upload.future;
          await notifier().ensureLoaded();
          final early = notifier().uploadPhoto(first.path!, wanted: () => true);
          final sending = notifier().sendMessage(
            'Which one?',
            attachments: const [first],
          );
          await pumpEventQueue();
          expect(fake.sends, isEmpty);
          upload.complete(const AssistantPhotoAttachment.uploaded(id: 7));
          expect((await early)?.id, 7);
          await sending;
          expect(fake.uploads, ['/tmp/a.jpg']);
          expect(fake.sentAttachments.single.single.toJson()?['id'], 7);
        },
      );

      test("a message's upload waits its turn behind a draft's", () async {
        final other = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (n, path) => n == 1
            ? other.future
            : Future.value(AssistantPhotoAttachment.uploaded(id: n));
        await notifier().ensureLoaded();
        final early = notifier().uploadPhoto(second.path!, wanted: () => true);
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        await pumpEventQueue();
        expect(fake.uploads, ['/tmp/b.jpg']);
        other.completeError(TimeoutException('PUT'));
        await expectLater(early, throwsA(isA<TimeoutException>()));
        await sending;
        expect(fake.uploads, ['/tmp/b.jpg', '/tmp/a.jpg']);
        expect(fake.sentAttachments.single.single.toJson()?['id'], 2);
      });

      test('one its draft gave up on before its turn is uploaded for the '
          'message that took it', () async {
        final other = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (n, path) => n == 1
            ? other.future
            : Future.value(AssistantPhotoAttachment.uploaded(id: n));
        await notifier().ensureLoaded();
        unawaited(notifier().uploadPhoto(second.path!, wanted: () => true));
        final early = notifier().uploadPhoto(first.path!, wanted: () => false);
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        other.complete(const AssistantPhotoAttachment.uploaded(id: 1));
        expect(await early, isNull);
        await sending;
        expect(fake.uploads, ['/tmp/b.jpg', '/tmp/a.jpg']);
        expect(fake.sentAttachments.single.single.toJson()?['id'], 2);
      });

      test('one still waiting its turn is dropped by Stop', () async {
        final other = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => other.future;
        await notifier().ensureLoaded();
        unawaited(notifier().uploadPhoto(second.path!, wanted: () => true));
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        await pumpEventQueue();
        await notifier().stopReply();
        other.complete(const AssistantPhotoAttachment.uploaded(id: 1));
        await sending;
        expect(fake.uploads, ['/tmp/b.jpg']);
        expect(fake.sends, isEmpty);
      });

      test('one still waiting its turn is not uploaded for the next '
          'account', () async {
        final other = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => other.future;
        await notifier().ensureLoaded();
        unawaited(notifier().uploadPhoto(second.path!, wanted: () => true));
        final waiting = notifier().uploadPhoto(first.path!, wanted: () => true);
        await pumpEventQueue();
        await AuthStorage.clear();
        other.complete(const AssistantPhotoAttachment.uploaded(id: 1));
        await expectLater(waiting, throwsA(isA<SessionChangedException>()));
        expect(fake.uploads, ['/tmp/b.jpg']);
      });

      test('one landing before the message gets to it is still used', () async {
        final device = Completer<AssistantDeviceContext>();
        AssistantChatNotifier.readDeviceContext = () => device.future;
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await notifier().ensureLoaded();
        final early = notifier().uploadPhoto(first.path!, wanted: () => true);
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        upload.complete(const AssistantPhotoAttachment.uploaded(id: 7));
        await early;
        await pumpEventQueue();
        device.complete((timezone: null, latitude: null, longitude: null));
        await sending;
        expect(fake.uploads, ['/tmp/a.jpg']);
        expect(fake.sentAttachments.single.single.toJson()?['id'], 7);
      });

      test('one on its way that fails is uploaded again for the '
          'message', () async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (n, path) => n == 1
            ? upload.future
            : Future.value(AssistantPhotoAttachment.uploaded(id: n));
        await notifier().ensureLoaded();
        final early = notifier().uploadPhoto(first.path!, wanted: () => true);
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        upload.completeError(Exception('PUT failed'));
        await expectLater(early, throwsException);
        await sending;
        expect(fake.uploads, ['/tmp/a.jpg', '/tmp/a.jpg']);
        expect(fake.sentAttachments.single.single.toJson()?['id'], 2);
      });

      test('a paused assistant refusing the upload pauses it here', () async {
        fake.onUpload = (_, _) async =>
            throw assistantApiError(503, 'FEATURE_DISABLED');
        await notifier().ensureLoaded();
        await notifier().sendMessage('Which one?', attachments: const [first]);
        expect(read().disabled, isTrue);
        expect(read().messages.single.errorCode, 'FEATURE_DISABLED');
      });

      group('whose upload expired', () {
        late Directory dir;
        late AssistantPhotoAttachment kept;

        setUp(() {
          dir = Directory.systemTemp.createTempSync('uwearis_photo');
          final file = File('${dir.path}/a.jpg')..writeAsBytesSync([1]);
          kept = AssistantPhotoAttachment.uploaded(id: 7, path: file.path);
          fake.onSend = (n, _) => n == 1
              ? Stream.error(
                  const ApiException(
                    statusCode: 422,
                    errorCode: 'ASSISTANT_ATTACHMENT_UNAVAILABLE',
                    message: 'x',
                    params: {
                      'attachments': [
                        {'type': 'image', 'id': 7},
                      ],
                    },
                  ),
                )
              : Stream.fromIterable(const [assistantStart, assistantEnd]);
        });

        tearDown(() => dir.deleteSync(recursive: true));

        test('is uploaded again by Retry', () async {
          await notifier().ensureLoaded();
          await notifier().sendMessage('Which one?', attachments: [kept]);
          final failed = read().messages.single;
          expect(failed.status, AssistantMessageStatus.failed);
          expect(failed.errorCode, isNull);
          expect(read().sendError, isNull);
          expect(notifier().canResendAttachments(failed), isTrue);

          await notifier().retryMessage(failed);
          expect(fake.uploads, [kept.path]);
          expect(fake.sentAttachments.last.single.toJson(), {
            'type': 'image',
            'id': 1,
          });
        });

        test('is Deleted when its file is gone too', () async {
          File(kept.path!).deleteSync();
          await notifier().ensureLoaded();
          await notifier().sendMessage('Which one?', attachments: [kept]);
          final failed = read().messages.single;
          expect(failed.attachments.single, isA<AssistantDeletedAttachment>());
          expect(failed.errorCode, 'ASSISTANT_ATTACHMENT_UNAVAILABLE');
        });
      });

      test('Stop during the upload sends nothing', () async {
        final upload = Completer<AssistantPhotoAttachment>();
        fake.onUpload = (_, _) => upload.future;
        await notifier().ensureLoaded();
        final sending = notifier().sendMessage(
          'Which one?',
          attachments: const [first],
        );
        await pumpEventQueue();
        await notifier().stopReply();
        upload.complete(const AssistantPhotoAttachment.uploaded(id: 1));
        await sending;
        await pumpEventQueue();
        expect(fake.sends, isEmpty);
        expect(read().replying, isFalse);
        expect(read().messages.single.status, AssistantMessageStatus.failed);
      });
    });

    test('attachments show at once, and Retry sends them again', () async {
      const shirt = AssistantGarmentAttachment(AssistantGarment(id: 12));
      fake.onSend = (n, _) => n == 1
          ? Stream.error(assistantApiError(500, 'INTERNAL_SERVER_ERROR'))
          : Stream.fromIterable(const [assistantStart, assistantEnd]);
      await notifier().ensureLoaded();
      final sending = notifier().sendMessage(
        'Style this',
        attachments: const [shirt],
      );
      expect(read().messages.single.attachments, [shirt]);
      await sending;

      final failed = read().messages.firstWhere(
        (m) => m.role == AssistantRole.user,
      );
      expect(notifier().canResendAttachments(failed), isTrue);
      await notifier().retryMessage(failed);
      expect(fake.sentAttachments, [
        [shirt],
        [shirt],
      ]);
      expect(read().messages.first.attachments, [shirt]);
    });

    test('a message whose attachment was deleted cannot be resent', () {
      expect(
        notifier().canResendAttachments(
          assistantMessage(
            1,
            AssistantRole.user,
            attachments: const [AssistantDeletedAttachment()],
          ),
        ),
        isFalse,
      );
    });

    test('one message at a time; blank or too long text is not sent', () async {
      final events = StreamController<AssistantStreamEvent>();
      fake.onSend = (_, _) => events.stream;
      await notifier().ensureLoaded();
      unawaited(notifier().sendMessage('first'));
      await pumpEventQueue();
      await notifier().sendMessage('second');
      await notifier().sendMessage('   ');
      expect(fake.sends.map((s) => s.text), ['first']);
      await events.close();
    });

    test('a refusal before the stream marks the message failed; Retry sends '
        'it as a new message', () async {
      fake.onSend = (n, _) => n == 1
          ? Stream.error(assistantApiError(402, 'INSUFFICIENT_POINTS'))
          : Stream.fromIterable(const [assistantStart, assistantEnd]);
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');

      final failed = read().messages.single;
      expect(failed.status, AssistantMessageStatus.failed);
      expect(failed.errorCode, 'INSUFFICIENT_POINTS');
      expect(read().sendError, isA<ApiException>());
      expect(read().replying, isFalse);

      await notifier().retryMessage(failed);
      expect(fake.sends.length, 2);
      expect(
        fake.sends[1].clientMessageId,
        isNot(fake.sends[0].clientMessageId),
      );
      expect(read().messages.map((m) => m.id), [10, 11]);
      expect(read().sendError, isNull);
    });

    test('FEATURE_DISABLED switches sending off', () async {
      fake.onCreate = () async =>
          throw assistantApiError(503, 'FEATURE_DISABLED');
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');
      expect(read().disabled, isTrue);
      await notifier().sendMessage('again');
      expect(fake.sends, isEmpty);

      notifier().clearPause();
      expect(read().disabled, isFalse);
    });

    test('ASSISTANT_BUSY is resent once with the same message id', () async {
      fake.onSend = (n, _) => n == 1
          ? Stream.error(assistantApiError(503, 'ASSISTANT_BUSY'))
          : Stream.fromIterable(const [assistantStart, assistantEnd]);
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');
      expect(fake.sends.length, 2);
      expect(fake.sends[1].clientMessageId, fake.sends[0].clientMessageId);
      expect(read().messages.last.status, AssistantMessageStatus.complete);
    });

    test(
      'a conversation deleted elsewhere: the message starts a new one',
      () async {
        fake.conversations.add(const AssistantConversation(id: 5));
        fake.stored[5] = [assistantMessage(1, AssistantRole.user)];
        fake.onSend = (n, _) => n == 1
            ? Stream.error(
                assistantApiError(404, 'ASSISTANT_CONVERSATION_NOT_FOUND'),
              )
            : Stream.fromIterable(const [assistantStart, assistantEnd]);
        await notifier().ensureLoaded();
        await notifier().sendMessage('hello');
        expect(fake.sends.map((s) => s.conversationId), [5, 100]);
        expect(fake.sends[1].clientMessageId, fake.sends[0].clientMessageId);
        expect(read().conversationId, 100);
        expect(read().messages.map((m) => m.id), [10, 11]);
      },
    );

    test('a mid-reply error marks the reply failed; Retry resends its '
        'question as a new message', () async {
      fake.onSend = (n, _) => Stream.fromIterable([
        AssistantMessageStart(userMessageId: 10 * n, messageId: 10 * n + 1),
        if (n == 1) ...[
          const AssistantStreamError(errorCode: 'ASSISTANT_REPLY_FAILED'),
          const AssistantMessageEnd(
            messageId: 11,
            status: AssistantMessageStatus.failed,
            errorCode: 'ASSISTANT_REPLY_FAILED',
          ),
        ] else
          AssistantMessageEnd(
            messageId: 10 * n + 1,
            status: AssistantMessageStatus.complete,
          ),
      ]);
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');
      final failed = read().messages.last;
      expect(failed.status, AssistantMessageStatus.failed);
      expect(failed.errorCode, 'ASSISTANT_REPLY_FAILED');

      await notifier().retryMessage(failed);
      expect(fake.sends[1].text, 'hello');
      expect(
        fake.sends[1].clientMessageId,
        isNot(fake.sends[0].clientMessageId),
      );
      expect(read().messages.map((m) => m.id), [10, 11, 20, 21]);
    });

    test('a replay replaces the reply it repeats', () async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(10, AssistantRole.user, clientMessageId: 'c1'),
        assistantMessage(11, AssistantRole.model, text: 'old', replyTo: 10),
      ];
      fake.onSend = (_, _) => Stream.fromIterable(const [
        AssistantMessageStart(userMessageId: 10, messageId: 11, replay: true),
        AssistantTextDelta('stored reply'),
        assistantEnd,
      ]);
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');
      expect(
        read().messages.where((m) => m.id == 11).single.text,
        'stored reply',
      );
    });
  });

  group('broken replies', () {
    test(
      'a stream broken after message_start re-reads the conversation',
      () async {
        fake.onSend = (_, send) {
          fake.stored[100] = [
            assistantMessage(
              10,
              AssistantRole.user,
              clientMessageId: send.clientMessageId,
            ),
            assistantMessage(
              11,
              AssistantRole.model,
              text: 'partial',
              status: AssistantMessageStatus.interrupted,
              replyTo: 10,
            ),
          ];
          return () async* {
            yield assistantStart;
            yield const AssistantTextDelta('part');
            throw const AssistantReplyInterruptedException(11);
          }();
        };
        await notifier().ensureLoaded();
        await notifier().sendMessage('hello');
        expect(read().replying, isFalse);
        await pumpEventQueue();
        expect(fake.messageReads.last.conversationId, 100);
        expect(read().messages.map((m) => m.id), [10, 11]);
        expect(read().messages.last.text, 'partial');
        expect(read().messages.last.status, AssistantMessageStatus.interrupted);
      },
    );

    test(
      'a message the backend turns out not to have is marked failed',
      () async {
        fake.onSend = (_, _) =>
            Stream.error(const AssistantReplyInterruptedException(null));
        await notifier().ensureLoaded();
        await notifier().sendMessage('hello');
        await pumpEventQueue();
        final message = read().messages.single;
        expect(message.id, isNegative);
        expect(message.status, AssistantMessageStatus.failed);
      },
    );

    test('a lost connection before the reply is checked against the '
        'conversation, not marked failed outright', () async {
      fake.onSend = (_, send) {
        fake.stored[100] = [
          assistantMessage(
            10,
            AssistantRole.user,
            clientMessageId: send.clientMessageId,
          ),
        ];
        return Stream.error(TimeoutException('headers'));
      };
      await notifier().ensureLoaded();
      await notifier().sendMessage('hello');
      expect(read().sendError, isA<TimeoutException>());
      await pumpEventQueue();
      expect(read().messages.single.id, 10);
    });
  });

  group('stopReply', () {
    test('cancels the stream and re-reads what the backend kept', () async {
      var cancelled = false;
      final events = StreamController<AssistantStreamEvent>(
        onCancel: () => cancelled = true,
      );
      fake.onSend = (_, send) {
        fake.stored[100] = [
          assistantMessage(
            10,
            AssistantRole.user,
            clientMessageId: send.clientMessageId,
          ),
          assistantMessage(
            11,
            AssistantRole.model,
            text: 'kept',
            status: AssistantMessageStatus.interrupted,
          ),
        ];
        return events.stream;
      };
      await notifier().ensureLoaded();
      final sent = notifier().sendMessage('hello');
      await pumpEventQueue();
      events.add(assistantStart);
      events.add(const AssistantTextDelta('ke'));
      await pumpEventQueue();

      await notifier().stopReply();
      await sent;
      expect(cancelled, isTrue);
      expect(read().replying, isFalse);
      expect(read().messages.last.status, AssistantMessageStatus.interrupted);

      events.add(const AssistantTextDelta('late'));
      await pumpEventQueue();
      expect(read().messages.last.text, 'kept');
    });

    test('before the stream opens, nothing is sent', () async {
      final create = Completer<AssistantConversation>();
      fake.onCreate = () => create.future;
      await notifier().ensureLoaded();
      final sent = notifier().sendMessage('hello');
      await pumpEventQueue();
      await notifier().stopReply();
      create.complete(const AssistantConversation(id: 100));
      await sent;
      expect(fake.sends, isEmpty);
      expect(read().replying, isFalse);
    });

    test(
      'switching conversation stops the reply and drops its events',
      () async {
        final events = StreamController<AssistantStreamEvent>();
        fake.onSend = (_, _) => events.stream;
        fake.stored[7] = [assistantMessage(70, AssistantRole.user)];
        await notifier().ensureLoaded();
        unawaited(notifier().sendMessage('hello'));
        await pumpEventQueue();
        await notifier().openConversation(7);
        events.add(assistantStart);
        await pumpEventQueue();
        expect(read().conversationId, 7);
        expect(read().messages.map((m) => m.id), [70]);
        expect(read().replying, isFalse);
      },
    );
  });

  test('syncConversation keeps older pages and a message the backend '
      "doesn't have", () async {
    fake.conversations.add(const AssistantConversation(id: 5));
    fake.stored[5] = [
      for (var i = 1; i <= 35; i++) assistantMessage(i, AssistantRole.user),
    ];
    await notifier().ensureLoaded();
    await notifier().loadOlderMessages();
    fake.onSend = (_, _) =>
        Stream.error(assistantApiError(429, 'ASSISTANT_RATE_LIMITED'));
    await notifier().sendMessage('unsent');
    fake.stored[5]!.add(assistantMessage(36, AssistantRole.model));

    await notifier().syncConversation();
    final ids = read().messages.map((m) => m.id).toList();
    expect(ids.take(36), [for (var i = 1; i <= 36; i++) i]);
    expect(ids.last, isNegative);
  });

  group('proposed actions', () {
    AssistantAction? actionOf(int id) => read().messages
        .expand((m) => m.cards)
        .whereType<AssistantPendingActionCard>()
        .where((c) => c.action.id == id)
        .firstOrNull
        ?.action;

    Future<AssistantAction> openWith(AssistantAction action) async {
      fake.conversations.add(const AssistantConversation(id: 5));
      fake.stored[5] = [
        assistantMessage(1, AssistantRole.user),
        assistantActionMessage(2, action),
      ];
      await notifier().ensureLoaded();
      return action;
    }

    void storeAction(AssistantAction action) {
      fake.stored[5]![1] = assistantActionMessage(2, action);
    }

    test('a confirm puts the result and its cards in the card, with the '
        "device's timezone", () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (_, id) async => AssistantActionOutcome(
        action: assistantAction(id, status: AssistantActionStatus.succeeded),
        cards: const [AssistantNavigateCard(screen: AssistantScreen.outfits)],
      );
      final done = notifier().confirmAction(action);
      expect(read().actionsInFlight, {30});
      await done;
      expect(read().actionsInFlight, isEmpty);
      expect(actionOf(30)!.status, AssistantActionStatus.succeeded);
      final card =
          read().messages.last.cards.single as AssistantPendingActionCard;
      expect(card.resultCards.single, isA<AssistantNavigateCard>());
      expect(fake.confirms.single.timezone, 'Asia/Taipei');
    });

    test('a second tap while a confirm is in flight sends nothing', () async {
      final action = await openWith(assistantAction(30));
      final answer = Completer<AssistantActionOutcome>();
      fake.onConfirm = (_, _) => answer.future;
      final first = notifier().confirmAction(action);
      await pumpEventQueue();
      await notifier().confirmAction(action);
      expect(fake.confirms, hasLength(1));
      answer.complete(
        AssistantActionOutcome(
          action: assistantAction(30, status: AssistantActionStatus.succeeded),
        ),
      );
      await first;
    });

    test('after no answer the key is kept, so the next tap replays that '
        'attempt', () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (n, id) async {
        if (n == 1) throw TimeoutException('lost');
        return AssistantActionOutcome(
          action: assistantAction(id, status: AssistantActionStatus.succeeded),
        );
      };
      await notifier().confirmAction(action);
      await pumpEventQueue();
      expect(read().actionErrors[30], isA<TimeoutException>());
      // The re-read shows it never started.
      expect(actionOf(30)!.status, AssistantActionStatus.pending);

      await notifier().confirmAction(actionOf(30)!);
      expect(fake.confirms[1].key, fake.confirms[0].key);
      expect(read().actionErrors, isEmpty);
    });

    test('a run found finished after no answer ends the key and the '
        'error', () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (_, _) async {
        storeAction(
          assistantAction(30, status: AssistantActionStatus.succeeded),
        );
        throw TimeoutException('lost');
      };
      await notifier().confirmAction(action);
      await pumpEventQueue();
      expect(actionOf(30)!.status, AssistantActionStatus.succeeded);
      expect(read().actionErrors, isEmpty);
    });

    test('a refusal ends the key: trying again is a new attempt', () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (n, id) async {
        if (n == 1) {
          storeAction(
            assistantAction(
              30,
              status: AssistantActionStatus.failed,
              errorCode: 'INSUFFICIENT_POINTS',
            ),
          );
          throw assistantApiError(402, 'INSUFFICIENT_POINTS');
        }
        return AssistantActionOutcome(
          action: assistantAction(id, status: AssistantActionStatus.succeeded),
        );
      };
      await notifier().confirmAction(action);
      await pumpEventQueue();
      expect(
        (read().actionErrors[30] as ApiException).errorCode,
        'INSUFFICIENT_POINTS',
      );
      expect(actionOf(30)!.status, AssistantActionStatus.failed);

      await notifier().confirmAction(actionOf(30)!);
      expect(fake.confirms[1].key, isNot(fake.confirms[0].key));
    });

    test('a run in progress elsewhere is followed until it finishes', () async {
      final action = await openWith(assistantAction(30));
      var reads = 0;
      fake.onConfirm = (_, _) async {
        storeAction(
          assistantAction(30, status: AssistantActionStatus.processing),
        );
        throw assistantApiError(409, 'ASSISTANT_ACTION_IN_PROGRESS');
      };
      final before = fake.messageReads.length;
      await notifier().confirmAction(action);
      expect(actionOf(30)!.status, AssistantActionStatus.processing);
      while (reads < 3) {
        await pumpEventQueue();
        reads = fake.messageReads.length - before;
      }
      storeAction(assistantAction(30, status: AssistantActionStatus.succeeded));
      await pumpEventQueue();
      expect(actionOf(30)!.status, AssistantActionStatus.succeeded);
      final settled = fake.messageReads.length;
      await pumpEventQueue();
      expect(fake.messageReads.length, settled);
    });

    test('an expired proposal shows as expired', () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (_, _) async =>
          throw assistantApiError(410, 'ASSISTANT_ACTION_EXPIRED');
      await notifier().confirmAction(action);
      expect(actionOf(30)!.status, AssistantActionStatus.expired);
      expect(read().actionErrors, isEmpty);
    });

    test('one already handled elsewhere is read again', () async {
      final action = await openWith(assistantAction(30));
      fake.onConfirm = (_, _) async {
        storeAction(
          assistantAction(30, status: AssistantActionStatus.cancelled),
        );
        throw assistantApiError(409, 'ASSISTANT_ACTION_ALREADY_HANDLED');
      };
      await notifier().confirmAction(action);
      await pumpEventQueue();
      expect(actionOf(30)!.status, AssistantActionStatus.cancelled);
    });

    test(
      'cancel marks the proposal cancelled; a refusal shows on the card',
      () async {
        final action = await openWith(assistantAction(30));
        await notifier().cancelAction(action);
        expect(fake.cancels, [30]);
        expect(actionOf(30)!.status, AssistantActionStatus.cancelled);

        storeAction(assistantAction(31));
        await notifier().syncConversation();
        fake.onCancel = (_) async =>
            throw assistantApiError(503, 'FEATURE_DISABLED');
        await notifier().cancelAction(assistantAction(31));
        expect(
          (read().actionErrors[31] as ApiException).errorCode,
          'FEATURE_DISABLED',
        );
      },
    );

    test('a confirmed try-on refreshes Outfits', () async {
      final outfits = _CountingOutfitsNotifier();
      container = ProviderContainer(
        overrides: [outfitsProvider.overrideWith(() => outfits)],
      );
      addTearDown(container.dispose);
      container.listen(outfitsProvider, (_, _) {});
      await container.read(outfitsProvider.future);
      final action = await openWith(assistantAction(30));
      await notifier().confirmAction(action);
      expect(outfits.refreshes, 1);
    });
  });
}

class _CountingOutfitsNotifier extends SeededOutfitsNotifier {
  _CountingOutfitsNotifier() : super(const []);

  int refreshes = 0;

  @override
  Future<void> refresh() async => refreshes++;
}
