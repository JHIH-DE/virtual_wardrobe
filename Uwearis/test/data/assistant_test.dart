import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/data/assistant.dart';

Map<String, dynamic> _action({String status = 'pending', Object? kind}) => {
  'id': 7,
  'action': kind ?? 'try_on',
  'summary': '試穿：黑色上衣 + 牛仔褲',
  'points': 20,
  'status': status,
  'expires_at': '2026-12-25T14:19:56+08:00',
  'error_code': null,
  'result': null,
};

void main() {
  group('AssistantAttachment.listFromJson', () {
    test('reads what was sent, in order', () {
      final attachments = AssistantAttachment.listFromJson([
        {
          'type': 'outfit',
          'id': 410,
          'available': true,
          'outfit': {
            'id': 410,
            'group_id': 88,
            'name': 'Office',
            'garment_ids': [1, 2],
            'image_url': null,
            'image_cache_key': null,
          },
        },
        {
          'type': 'garment',
          'id': 12,
          'available': true,
          'garment': {'id': 12, 'name': 'Tee'},
        },
      ]);
      final outfit = attachments[0] as AssistantOutfitAttachment;
      expect(outfit.outfit.name, 'Office');
      expect(outfit.outfit.garmentIds, [1, 2]);
      expect(outfit.toJson(), {'type': 'outfit', 'id': 410});
      expect((attachments[1] as AssistantGarmentAttachment).garment.id, 12);
    });

    test('one that is gone, or came without its detail, is deleted; an '
        'unknown type is left out', () {
      final attachments = AssistantAttachment.listFromJson([
        {'type': 'garment', 'id': 12, 'available': false, 'garment': null},
        {'type': 'outfit', 'id': 410, 'available': true},
        {'type': 'video', 'id': 3, 'available': true},
      ]);
      expect(attachments, hasLength(2));
      expect(attachments, everyElement(isA<AssistantDeletedAttachment>()));
      expect(attachments.first.toJson(), isNull);
    });

    test('a backend without the field gives none', () {
      expect(AssistantAttachment.listFromJson(null), isEmpty);
      expect(
        AssistantMessage.fromJson({
          'id': 1,
          'role': 'user',
          'text': 'hi',
          'status': 'complete',
        })!.attachments,
        isEmpty,
      );
    });
  });

  group('AssistantMessage.fromJson', () {
    test('reads every field and its cards in order', () {
      final message = AssistantMessage.fromJson({
        'id': 12,
        'role': 'model',
        'text': '你有 3 件黑色上衣',
        'status': 'complete',
        'error_code': null,
        'client_message_id': null,
        'reply_to_message_id': 11,
        'points_charged': 0,
        'created_at': '2026-12-25T14:00:00+08:00',
        'cards': [
          {
            'type': 'garments',
            'garments': [
              {
                'id': 9,
                'name': 'Tee',
                'category': 'Top',
                'color': 'Black',
                'image_url': 'https://x/9.jpg',
                'image_cache_key': 'g9',
              },
            ],
          },
          {'type': 'navigate', 'screen': 'closet', 'params': {}, 'label': null},
        ],
      })!;
      expect(message.role, AssistantRole.model);
      expect(message.status, AssistantMessageStatus.complete);
      expect(message.replyToMessageId, 11);
      expect(message.createdAt, DateTime.utc(2026, 12, 25, 6));
      final garments = message.cards[0] as AssistantGarmentsCard;
      expect(garments.garments.single.image?.cacheKey, 'g9');
      final navigate = message.cards[1] as AssistantNavigateCard;
      expect(navigate.screen, AssistantScreen.closet);
      expect(navigate.label, isNull);
    });

    test('a message with an unknown role is dropped; an unknown status is '
        'kept as unknown', () {
      expect(
        AssistantMessage.fromJson({'id': 1, 'role': 'system', 'text': ''}),
        isNull,
      );
      expect(
        AssistantMessage.fromJson({
          'id': 1,
          'role': 'user',
          'text': 'hi',
          'status': 'queued',
        })!.status,
        AssistantMessageStatus.unknown,
      );
    });

    test('ids sent as floats still parse', () {
      final message = AssistantMessage.fromJson({
        'id': 3.0,
        'role': 'user',
        'text': 'hi',
        'status': 'complete',
        'points_charged': 1.0,
      })!;
      expect(message.id, 3);
      expect(message.pointsCharged, 1);
    });
  });

  test('a photo reads back with its image, or as deleted once cleaned up', () {
    final attachments = AssistantAttachment.listFromJson([
      {
        'type': 'image',
        'id': 7,
        'available': true,
        'image': {
          'id': 7,
          'image_url': 'https://x/7.jpg',
          'image_cache_key': 'i7',
        },
      },
      {'type': 'image', 'id': 8, 'available': false, 'image': null},
    ]);
    final photo = attachments.first as AssistantPhotoAttachment;
    expect(photo.toJson(), {'type': 'image', 'id': 7});
    expect(photo.image?.cacheKey, 'i7');
    expect(photo.path, isNull);
    expect(attachments.last, isA<AssistantDeletedAttachment>());
  });

  test('a garment draft: card, and the detail that opens it', () {
    final json = {
      'id': 70,
      'status': 'ready',
      'name': 'Tee',
      'category': 'Top',
      'image_url': 'https://x/70.webp',
      'image_cache_key': 'd70',
      'garment_id': null,
    };
    final card =
        AssistantCard.fromJson({'type': 'garment_draft', 'draft': json})
            as AssistantGarmentDraftCard;
    expect(card.draft.status, AssistantGarmentDraftStatus.ready);
    expect(card.draft.image?.cacheKey, 'd70');

    final detail = AssistantGarmentDraftDetail.fromJson({
      ...json,
      'metadata': {'category': 'Top'},
      'analysis_token': 'an-1',
      'flat_lay_token': null,
    })!;
    expect(detail.metadata, {'category': 'Top'});
    expect(detail.analysisToken, 'an-1');
    expect(detail.flatLayToken, isNull);
  });

  group('AssistantCard.fromJson', () {
    test('drops an unknown type, an unknown screen, and a screen missing a '
        'parameter it needs', () {
      final cards = AssistantCard.listFromJson([
        {'type': 'poll'},
        {'type': 'navigate', 'screen': 'shop', 'params': {}},
        {'type': 'navigate', 'screen': 'garment_detail', 'params': {}},
        {
          'type': 'navigate',
          'screen': 'outfit_detail',
          'params': {'outfit_id': 4},
        },
        {
          'type': 'navigate',
          'screen': 'daily_outfit',
          'params': {'date': '2026-12-26'},
          'label': '查看明天穿搭',
        },
        'not a map',
      ]);
      final navigate = cards.single as AssistantNavigateCard;
      expect(navigate.screen, AssistantScreen.dailyOutfit);
      expect(navigate.date, '2026-12-26');
      expect(navigate.label, '查看明天穿搭');
    });

    test('create_outfit reads its garment ids, possibly none', () {
      final cards = AssistantCard.listFromJson([
        {
          'type': 'navigate',
          'screen': 'create_outfit',
          'params': {
            'garment_ids': [9, 88.0, 'x'],
          },
        },
        {'type': 'navigate', 'screen': 'create_outfit', 'params': {}},
      ]);
      expect((cards[0] as AssistantNavigateCard).garmentIds, [9, 88]);
      expect((cards[1] as AssistantNavigateCard).garmentIds, isEmpty);
    });

    test('an outfit without a try-on photo keeps its garment images; an '
        'outfit without a group id is dropped', () {
      final card =
          AssistantCard.fromJson({
                'type': 'outfits',
                'outfits': [
                  {
                    'id': 410,
                    'group_id': 253,
                    'name': 'Weekend',
                    'garment_ids': [9, 88],
                    'image_url': null,
                    'image_cache_key': null,
                    'garment_images': [
                      {'image_url': 'https://x/9.jpg', 'image_cache_key': 'g9'},
                      {'image_url': null, 'image_cache_key': null},
                    ],
                  },
                  {'id': 411, 'name': 'No group'},
                ],
              })
              as AssistantOutfitsCard;
      final outfit = card.outfits.single;
      expect(outfit.image, isNull);
      expect(outfit.garmentImages.map((i) => i.url), ['https://x/9.jpg']);
      expect(outfit.garmentIds, [9, 88]);
    });

    test('a pending action carries its result cards', () {
      final card =
          AssistantCard.fromJson({
                'type': 'pending_action',
                'action': _action(status: 'succeeded'),
                'result_cards': [
                  {
                    'type': 'outfits',
                    'outfits': [
                      {'id': 1, 'group_id': 2},
                    ],
                  },
                ],
              })
              as AssistantPendingActionCard;
      expect(card.action.kind, AssistantActionKind.tryOn);
      expect(card.action.status, AssistantActionStatus.succeeded);
      expect(card.action.points, 20);
      expect(card.action.expiresAt, DateTime.utc(2026, 12, 25, 6, 19, 56));
      expect(card.resultCards.single, isA<AssistantOutfitsCard>());
    });

    test('an action of an unknown kind or status is kept, without '
        'buttons', () {
      final card =
          AssistantCard.fromJson({
                'type': 'pending_action',
                'action': _action(status: 'paused', kind: 'book_flight'),
              })
              as AssistantPendingActionCard;
      expect(card.action.kind, isNull);
      expect(card.action.summary, isNotEmpty);
      expect(card.action.status.canConfirm, isFalse);
      expect(card.action.status.canCancel, isFalse);
    });

    test('a pending action without a readable action is dropped', () {
      expect(AssistantCard.fromJson({'type': 'pending_action'}), isNull);
    });
  });

  test('AssistantActionStatus offers Confirm and Cancel on pending and '
      'failed', () {
    expect(AssistantActionStatus.values.where((s) => s.canConfirm), [
      AssistantActionStatus.pending,
      AssistantActionStatus.failed,
    ]);
    expect(AssistantActionStatus.values.where((s) => s.canCancel), [
      AssistantActionStatus.pending,
      AssistantActionStatus.failed,
    ]);
  });

  test('AssistantMessagePage pages back from the oldest item', () {
    final page = AssistantMessagePage.fromJson({
      'items': [
        {'id': 20, 'role': 'model', 'text': 'b'},
        {'id': 19, 'role': 'user', 'text': 'a'},
      ],
      'has_more': true,
    });
    expect(page.nextBeforeId, 19);
    expect(
      AssistantMessagePage.fromJson({
        'items': [],
        'has_more': false,
      }).nextBeforeId,
      isNull,
    );
  });

  test('AssistantConversationPage knows whether more pages follow', () {
    final page = AssistantConversationPage.fromJson({
      'items': [
        {'id': 1, 'title': null},
        {'title': 'no id'},
      ],
      'total': 21,
      'page': 1,
      'size': 20,
    });
    expect(page.items.single.id, 1);
    expect(page.hasMore, isTrue);
  });

  group('AssistantStreamEvent.fromSse', () {
    test('reads each known event', () {
      final start =
          AssistantStreamEvent.fromSse('message_start', {
                'conversation_id': 1,
                'user_message_id': 10,
                'message_id': 11,
                'points_charged': 0,
                'free_left_today': 9,
                'replay': true,
              })
              as AssistantMessageStart;
      expect(start.messageId, 11);
      expect(start.freeLeftToday, 9);
      expect(start.replay, isTrue);

      expect(
        (AssistantStreamEvent.fromSse('text_delta', {'text': '你'})
                as AssistantTextDelta)
            .text,
        '你',
      );
      expect(
        (AssistantStreamEvent.fromSse('tool_status', {
                  'tool': 'search_garments',
                  'label': '正在查衣櫃…',
                })
                as AssistantToolStatus)
            .label,
        '正在查衣櫃…',
      );
      final error =
          AssistantStreamEvent.fromSse('error', {
                'error_code': 'ASSISTANT_REPLY_FAILED',
                'message': '回覆失敗',
                'refunded': true,
              })
              as AssistantStreamError;
      expect(error.refunded, isTrue);
      final end =
          AssistantStreamEvent.fromSse('message_end', {
                'message_id': 11,
                'status': 'failed',
                'points_charged': 0,
                'free_left_today': 10,
                'error_code': 'ASSISTANT_REPLY_FAILED',
              })
              as AssistantMessageEnd;
      expect(end.status, AssistantMessageStatus.failed);
      expect(end.errorCode, 'ASSISTANT_REPLY_FAILED');
    });

    test('an unknown event, an unknown card and an empty delta are '
        'skipped', () {
      expect(AssistantStreamEvent.fromSse('typing', {}), isNull);
      expect(AssistantStreamEvent.fromSse('card', {'type': 'poll'}), isNull);
      expect(AssistantStreamEvent.fromSse('text_delta', {'text': ''}), isNull);
      expect(
        AssistantStreamEvent.fromSse('message_start', {'replay': false}),
        isNull,
      );
    });
  });
}
