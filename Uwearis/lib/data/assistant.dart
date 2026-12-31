/// `/assistant` (backend docs/requirements/assistant_api.md). Parsing is
/// lenient everywhere: the backend adds card types, screens, actions and
/// statuses over time, and an older build must skip what it doesn't know
/// instead of failing the whole message.
library;

import 'garment.dart';
import 'outfit.dart';

int? _int(Object? v) => v is int ? v : (v is num ? v.toInt() : null);

String? _string(Object? v) => v is String ? v : null;

String? _nonEmpty(Object? v) => v is String && v.isNotEmpty ? v : null;

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v) : null;

Map<String, dynamic>? _map(Object? v) => v is Map<String, dynamic> ? v : null;

List<Map<String, dynamic>> _maps(Object? v) =>
    v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

class AssistantConversation {
  final int id;
  final String? title;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AssistantConversation({
    required this.id,
    this.title,
    this.createdAt,
    this.updatedAt,
  });

  AssistantConversation copyWith({String? title}) => AssistantConversation(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  static AssistantConversation? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    if (id == null) return null;
    return AssistantConversation(
      id: id,
      title: _nonEmpty(json['title']),
      createdAt: _time(json['created_at']),
      updatedAt: _time(json['updated_at']),
    );
  }
}

class AssistantConversationPage {
  final List<AssistantConversation> items;
  final int total;
  final int page;
  final int size;

  const AssistantConversationPage({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  bool get hasMore => page * size < total;

  factory AssistantConversationPage.fromJson(Map<String, dynamic> json) {
    return AssistantConversationPage(
      items: _maps(json['items'])
          .map(AssistantConversation.fromJson)
          .whereType<AssistantConversation>()
          .toList(),
      total: _int(json['total']) ?? 0,
      page: _int(json['page']) ?? 1,
      size: _int(json['size']) ?? 0,
    );
  }
}

enum AssistantRole {
  user('user'),
  model('model');

  final String apiValue;
  const AssistantRole(this.apiValue);

  static AssistantRole? fromApiValue(Object? value) {
    for (final role in values) {
      if (role.apiValue == value) return role;
    }
    return null;
  }
}

enum AssistantMessageStatus {
  streaming('streaming'),
  complete('complete'),
  interrupted('interrupted'),
  failed('failed'),

  /// A status added after this build.
  unknown('');

  final String apiValue;
  const AssistantMessageStatus(this.apiValue);

  static AssistantMessageStatus fromApiValue(Object? value) {
    for (final status in values) {
      if (status != unknown && status.apiValue == value) return status;
    }
    return unknown;
  }
}

class AssistantMessage {
  final int id;
  final AssistantRole role;
  final String text;
  final AssistantMessageStatus status;
  final String? errorCode;
  final String? clientMessageId;
  final int? replyToMessageId;

  /// Only on user messages: what sending it cost.
  final int pointsCharged;
  final List<AssistantCard> cards;

  /// Only on user messages: what was sent with the text.
  final List<AssistantAttachment> attachments;
  final DateTime? createdAt;

  const AssistantMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.status,
    this.errorCode,
    this.clientMessageId,
    this.replyToMessageId,
    this.pointsCharged = 0,
    this.cards = const [],
    this.attachments = const [],
    this.createdAt,
  });

  /// Null for a message without an id or with a role this build doesn't know.
  static AssistantMessage? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    final role = AssistantRole.fromApiValue(json['role']);
    if (id == null || role == null) return null;
    return AssistantMessage(
      id: id,
      role: role,
      text: _string(json['text']) ?? '',
      status: AssistantMessageStatus.fromApiValue(json['status']),
      errorCode: _nonEmpty(json['error_code']),
      clientMessageId: _nonEmpty(json['client_message_id']),
      replyToMessageId: _int(json['reply_to_message_id']),
      pointsCharged: _int(json['points_charged']) ?? 0,
      cards: AssistantCard.listFromJson(json['cards']),
      attachments: AssistantAttachment.listFromJson(json['attachments']),
      createdAt: _time(json['created_at']),
    );
  }

  /// A reply being streamed, or a sent message, is patched in place.
  AssistantMessage copyWith({
    int? id,
    String? text,
    AssistantMessageStatus? status,
    String? errorCode,
    bool clearErrorCode = false,
    int? replyToMessageId,
    int? pointsCharged,
    List<AssistantCard>? cards,
    List<AssistantAttachment>? attachments,
  }) {
    return AssistantMessage(
      id: id ?? this.id,
      role: role,
      text: text ?? this.text,
      status: status ?? this.status,
      errorCode: clearErrorCode ? null : (errorCode ?? this.errorCode),
      clientMessageId: clientMessageId,
      replyToMessageId: replyToMessageId ?? this.replyToMessageId,
      pointsCharged: pointsCharged ?? this.pointsCharged,
      cards: cards ?? this.cards,
      attachments: attachments ?? this.attachments,
      createdAt: createdAt,
    );
  }
}

/// One page of a conversation, newest first.
class AssistantMessagePage {
  final List<AssistantMessage> items;
  final bool hasMore;

  const AssistantMessagePage({required this.items, required this.hasMore});

  /// The `before_id` for the next (older) page.
  int? get nextBeforeId => hasMore && items.isNotEmpty ? items.last.id : null;

  factory AssistantMessagePage.fromJson(Map<String, dynamic> json) {
    return AssistantMessagePage(
      items: _maps(
        json['items'],
      ).map(AssistantMessage.fromJson).whereType<AssistantMessage>().toList(),
      hasMore: json['has_more'] == true,
    );
  }
}

/// A signed image URL and the stable key the image cache stores it under.
class AssistantImage {
  final String url;
  final String? cacheKey;

  const AssistantImage({required this.url, this.cacheKey});

  static AssistantImage? fromJson(Object? urlValue, Object? cacheKeyValue) {
    final url = _nonEmpty(urlValue);
    if (url == null) return null;
    return AssistantImage(url: url, cacheKey: _nonEmpty(cacheKeyValue));
  }
}

class AssistantGarment {
  final int id;
  final String? name;
  final String? category;
  final String? color;
  final AssistantImage? image;

  const AssistantGarment({
    required this.id,
    this.name,
    this.category,
    this.color,
    this.image,
  });

  static AssistantGarment? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    if (id == null) return null;
    return AssistantGarment(
      id: id,
      name: _nonEmpty(json['name']),
      category: _nonEmpty(json['category']),
      color: _nonEmpty(json['color']),
      image: AssistantImage.fromJson(
        json['image_url'],
        json['image_cache_key'],
      ),
    );
  }
}

class AssistantOutfit {
  final int id;
  final int groupId;
  final String? name;
  final List<int> garmentIds;

  /// The try-on photo; null for a manual outfit, which shows [garmentImages]
  /// as a collage.
  final AssistantImage? image;
  final List<AssistantImage> garmentImages;

  const AssistantOutfit({
    required this.id,
    required this.groupId,
    this.name,
    this.garmentIds = const [],
    this.image,
    this.garmentImages = const [],
  });

  static AssistantOutfit? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    final groupId = _int(json['group_id']);
    if (id == null || groupId == null) return null;
    final ids = json['garment_ids'];
    return AssistantOutfit(
      id: id,
      groupId: groupId,
      name: _nonEmpty(json['name']),
      garmentIds: ids is List
          ? ids.map(_int).whereType<int>().toList()
          : const [],
      image: AssistantImage.fromJson(
        json['image_url'],
        json['image_cache_key'],
      ),
      garmentImages: _maps(json['garment_images'])
          .map(
            (m) =>
                AssistantImage.fromJson(m['image_url'], m['image_cache_key']),
          )
          .whereType<AssistantImage>()
          .toList(),
    );
  }
}

/// An attached garment or outfit was deleted before the message was sent.
const attachmentUnavailableErrorCode = 'ASSISTANT_ATTACHMENT_UNAVAILABLE';

/// 422 from a photo's upload: not an image the backend reads, or too large.
const photoInvalidErrorCode = 'ASSISTANT_IMAGE_INVALID';

/// Something the user puts in a message. A garment or an outfit is a
/// reference to the saved one, never a copy.
sealed class AssistantAttachment {
  const AssistantAttachment();

  /// The request's `{type, id}`; null for one that can't be sent (as it is).
  Map<String, Object>? toJson() => null;

  /// Skips a type this build doesn't know.
  static List<AssistantAttachment> listFromJson(Object? json) =>
      _maps(json).map(_fromJson).whereType<AssistantAttachment>().toList();

  static AssistantAttachment? _fromJson(Map<String, dynamic> json) {
    final type = json['type'];
    if (type != AssistantGarmentAttachment.type &&
        type != AssistantOutfitAttachment.type &&
        type != AssistantPhotoAttachment.type) {
      return null;
    }
    final detail = _map(json[type]);
    if (json['available'] != true || detail == null) {
      return const AssistantDeletedAttachment();
    }
    if (type == AssistantPhotoAttachment.type) {
      return AssistantPhotoAttachment.fromJson(detail) ??
          const AssistantDeletedAttachment();
    }
    if (type == AssistantGarmentAttachment.type) {
      final garment = AssistantGarment.fromJson(detail);
      return garment == null
          ? const AssistantDeletedAttachment()
          : AssistantGarmentAttachment(garment);
    }
    final outfit = AssistantOutfit.fromJson(detail);
    return outfit == null
        ? const AssistantDeletedAttachment()
        : AssistantOutfitAttachment(outfit);
  }
}

/// A photo from the camera or the album. Uploaded once it is added (with AI
/// consent), else when its message is sent; the backend keeps it for a
/// limited time.
class AssistantPhotoAttachment extends AssistantAttachment {
  static const type = 'image';

  /// The file on this device; null for one read back from the backend.
  final String? path;

  /// Null until uploaded.
  final int? id;
  final AssistantImage? image;

  const AssistantPhotoAttachment(String this.path) : id = null, image = null;

  const AssistantPhotoAttachment.uploaded({
    required int this.id,
    this.path,
    this.image,
  });

  /// The backend's `AssistantImageOut`; null without an id.
  static AssistantPhotoAttachment? fromJson(
    Map<String, dynamic> json, {
    String? path,
  }) {
    final id = _int(json['id']);
    if (id == null) return null;
    return AssistantPhotoAttachment.uploaded(
      id: id,
      path: path,
      image: AssistantImage.fromJson(
        json['image_url'],
        json['image_cache_key'],
      ),
    );
  }

  @override
  Map<String, Object>? toJson() => switch (id) {
    final id? => {'type': type, 'id': id},
    null => null,
  };
}

class AssistantGarmentAttachment extends AssistantAttachment {
  static const type = 'garment';

  final AssistantGarment garment;
  const AssistantGarmentAttachment(this.garment);

  /// [garment] must be saved (have an id).
  AssistantGarmentAttachment.of(Garment garment)
    : garment = AssistantGarment(
        id: garment.id!,
        name: _nonEmpty(garment.name),
        category: garment.category.apiValue,
        color: garment.color,
        image: AssistantImage.fromJson(garment.imageUrl, garment.imageCacheKey),
      );

  @override
  Map<String, Object> toJson() => {'type': type, 'id': garment.id};
}

class AssistantOutfitAttachment extends AssistantAttachment {
  static const type = 'outfit';

  final AssistantOutfit outfit;
  const AssistantOutfitAttachment(this.outfit);

  /// [title] as the app shows it: a version may have no name of its own.
  AssistantOutfitAttachment.of(Outfit outfit, {required String title})
    : outfit = AssistantOutfit(
        id: outfit.id,
        groupId: outfit.groupId,
        name: title,
        garmentIds: outfit.garmentIds,
        image: AssistantImage.fromJson(
          outfit.imageUrl,
          outfit.resultImageCacheKey,
        ),
      );

  @override
  Map<String, Object> toJson() => {'type': type, 'id': outfit.id};
}

/// A garment, outfit or photo in an earlier message that no longer exists.
class AssistantDeletedAttachment extends AssistantAttachment {
  const AssistantDeletedAttachment();
}

/// The App screens a navigate card can open.
enum AssistantScreen {
  closet('closet'),
  garmentDetail('garment_detail'),
  addGarment('add_garment'),
  outfits('outfits'),
  outfitDetail('outfit_detail'),
  createOutfit('create_outfit'),
  dailyOutfit('daily_outfit'),
  trips('trips'),
  tripDetail('trip_detail'),
  matchLook('match_look'),
  wardrobeInsights('wardrobe_insights'),
  points('points'),
  profile('profile');

  final String apiValue;
  const AssistantScreen(this.apiValue);

  static AssistantScreen? fromApiValue(Object? value) {
    for (final screen in values) {
      if (screen.apiValue == value) return screen;
    }
    return null;
  }
}

/// What a suggested question is about. Picks its icon only: the backend words
/// the question.
enum AssistantSuggestionKind {
  todayOutfit('today_outfit'),
  tripPacking('trip_packing'),
  newOutfit('new_outfit'),
  closetGaps('closet_gaps'),
  styleGarment('style_garment'),
  garmentTemperature('garment_temperature'),
  garmentOutfits('garment_outfits'),
  combineGarments('combine_garments'),
  styleGarments('style_garments'),
  reviewOutfit('review_outfit'),
  outfitToday('outfit_today'),
  improveOutfit('improve_outfit'),
  pickOutfit('pick_outfit'),
  compareOutfits('compare_outfits'),
  photoLook('photo_look'),
  photoPair('photo_pair'),
  photoSize('photo_size'),
  photoAdd('photo_add'),
  photoCombine('photo_combine'),
  photoReview('photo_review'),
  photoRecreate('photo_recreate'),
  photoCompare('photo_compare'),
  styleMixed('style_mixed');

  final String apiValue;
  const AssistantSuggestionKind(this.apiValue);

  static AssistantSuggestionKind? fromApiValue(Object? value) {
    for (final kind in values) {
      if (kind.apiValue == value) return kind;
    }
    return null;
  }
}

/// A question the user can send with one tap.
class AssistantSuggestion {
  /// Null for a kind added after this build.
  final AssistantSuggestionKind? kind;
  final String text;

  const AssistantSuggestion({this.kind, required this.text});

  /// Skips one without text.
  static List<AssistantSuggestion> listFromJson(Object? json) => [
    for (final item in _maps(json))
      if (_nonEmpty(item['text']) case final text?)
        AssistantSuggestion(
          kind: AssistantSuggestionKind.fromApiValue(item['kind']),
          text: text,
        ),
  ];
}

/// [imagesPending]: the backend is still working out what an attached photo
/// shows, so [items] are the general questions; asking again soon gets better
/// ones.
typedef AssistantSuggestions = ({
  List<AssistantSuggestion> items,
  bool imagesPending,
});

/// Today's weather as the app shows it, for the suggested questions.
typedef AssistantSuggestionWeather = ({
  String? place,
  double minC,
  double maxC,
});

enum AssistantActionKind {
  tryOn('try_on'),
  outfitAdvice('outfit_advice'),
  dailyGenerate('daily_generate'),
  pinDailyOutfit('pin_daily_outfit'),
  addSavedOutfitToTrip('add_saved_outfit_to_trip'),
  addToSuitcase('add_to_suitcase'),
  updateGarment('update_garment'),
  analyzeGarmentPhoto('analyze_garment_photo');

  final String apiValue;
  const AssistantActionKind(this.apiValue);

  static AssistantActionKind? fromApiValue(Object? value) {
    for (final kind in values) {
      if (kind.apiValue == value) return kind;
    }
    return null;
  }
}

enum AssistantActionStatus {
  pending('pending'),
  processing('processing'),
  succeeded('succeeded'),
  failed('failed'),
  cancelled('cancelled'),
  expired('expired'),

  /// A status added after this build: shown without buttons.
  unknown('');

  final String apiValue;
  const AssistantActionStatus(this.apiValue);

  static AssistantActionStatus fromApiValue(Object? value) {
    for (final status in values) {
      if (status != unknown && status.apiValue == value) return status;
    }
    return unknown;
  }

  /// Confirm is offered: a pending proposal, or a failed one tried again
  /// with a new key.
  bool get canConfirm => this == pending || this == failed;

  /// A failed proposal can still be dropped instead of tried again.
  bool get canCancel => this == pending || this == failed;
}

/// An operation the assistant proposed; it runs only once the user confirms.
class AssistantAction {
  final int id;

  /// Null for a kind added after this build; [summary] still describes it.
  final AssistantActionKind? kind;

  /// Already in the user's language.
  final String summary;

  /// The price when proposed; 0 is free.
  final int points;
  final AssistantActionStatus status;

  /// When a pending proposal stops being confirmable.
  final DateTime? expiresAt;
  final String? errorCode;

  /// Depends on [kind], e.g. try_on: `{outfit_id, group_id, name}`.
  final Map<String, dynamic>? result;

  const AssistantAction({
    required this.id,
    this.kind,
    required this.summary,
    this.points = 0,
    required this.status,
    this.expiresAt,
    this.errorCode,
    this.result,
  });

  AssistantAction copyWith({AssistantActionStatus? status}) => AssistantAction(
    id: id,
    kind: kind,
    summary: summary,
    points: points,
    status: status ?? this.status,
    expiresAt: expiresAt,
    errorCode: errorCode,
    result: result,
  );

  static AssistantAction? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    if (id == null) return null;
    return AssistantAction(
      id: id,
      kind: AssistantActionKind.fromApiValue(json['action']),
      summary: _string(json['summary']) ?? '',
      points: _int(json['points']) ?? 0,
      status: AssistantActionStatus.fromApiValue(json['status']),
      expiresAt: _time(json['expires_at']),
      errorCode: _nonEmpty(json['error_code']),
      result: _map(json['result']),
    );
  }
}

sealed class AssistantCard {
  const AssistantCard();

  /// Null for an unknown type or a card missing what it needs to show.
  static AssistantCard? fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'garments':
        final garments = _maps(
          json['garments'],
        ).map(AssistantGarment.fromJson).whereType<AssistantGarment>().toList();
        return garments.isEmpty ? null : AssistantGarmentsCard(garments);
      case 'outfits':
        final outfits = _maps(
          json['outfits'],
        ).map(AssistantOutfit.fromJson).whereType<AssistantOutfit>().toList();
        return outfits.isEmpty ? null : AssistantOutfitsCard(outfits);
      case 'navigate':
        return AssistantNavigateCard._fromJson(json);
      case 'garment_draft':
        final draft = _map(json['draft']);
        final parsed = draft == null
            ? null
            : AssistantGarmentDraft.fromJson(draft);
        return parsed == null ? null : AssistantGarmentDraftCard(parsed);
      case 'pending_action':
        final action = _map(json['action']);
        final parsed = action == null ? null : AssistantAction.fromJson(action);
        if (parsed == null) return null;
        return AssistantPendingActionCard(
          action: parsed,
          resultCards: listFromJson(json['result_cards']),
        );
    }
    return null;
  }

  static List<AssistantCard> listFromJson(Object? value) => _maps(
    value,
  ).map(AssistantCard.fromJson).whereType<AssistantCard>().toList();
}

class AssistantGarmentsCard extends AssistantCard {
  final List<AssistantGarment> garments;
  const AssistantGarmentsCard(this.garments);
}

class AssistantOutfitsCard extends AssistantCard {
  final List<AssistantOutfit> outfits;
  const AssistantOutfitsCard(this.outfits);
}

class AssistantNavigateCard extends AssistantCard {
  final AssistantScreen screen;

  /// Null: the App's default text for [screen].
  final String? label;

  /// garment_detail.
  final int? garmentId;

  /// outfit_detail (with [groupId]).
  final int? outfitId;
  final int? groupId;

  /// create_outfit: preselected garments, possibly none.
  final List<int> garmentIds;

  /// daily_outfit: `YYYY-MM-DD`.
  final String? date;

  /// trip_detail.
  final int? tripId;

  const AssistantNavigateCard({
    required this.screen,
    this.label,
    this.garmentId,
    this.outfitId,
    this.groupId,
    this.garmentIds = const [],
    this.date,
    this.tripId,
  });

  /// Null for an unknown screen, or one missing a parameter it needs.
  static AssistantNavigateCard? _fromJson(Map<String, dynamic> json) {
    final screen = AssistantScreen.fromApiValue(json['screen']);
    if (screen == null) return null;
    final params = _map(json['params']) ?? const <String, dynamic>{};
    final ids = params['garment_ids'];
    final card = AssistantNavigateCard(
      screen: screen,
      label: _nonEmpty(json['label']),
      garmentId: _int(params['garment_id']),
      outfitId: _int(params['outfit_id']),
      groupId: _int(params['group_id']),
      garmentIds: ids is List
          ? ids.map(_int).whereType<int>().toList()
          : const [],
      date: _nonEmpty(params['date']),
      tripId: _int(params['trip_id']),
    );
    final complete = switch (screen) {
      AssistantScreen.garmentDetail => card.garmentId != null,
      AssistantScreen.outfitDetail =>
        card.outfitId != null && card.groupId != null,
      AssistantScreen.dailyOutfit => card.date != null,
      AssistantScreen.tripDetail => card.tripId != null,
      _ => true,
    };
    return complete ? card : null;
  }
}

enum AssistantGarmentDraftStatus {
  ready('ready'),
  added('added'),
  expired('expired'),

  /// A status added after this build: shown without buttons.
  unknown('');

  final String apiValue;
  const AssistantGarmentDraftStatus(this.apiValue);

  static AssistantGarmentDraftStatus fromApiValue(Object? value) {
    for (final status in values) {
      if (status != unknown && status.apiValue == value) return status;
    }
    return unknown;
  }
}

/// An analysed photo that isn't in the closet yet. The user checks it in
/// Garment Details, which adds it.
class AssistantGarmentDraft {
  final int id;
  final AssistantGarmentDraftStatus status;
  final String? name;
  final String? category;

  /// The cut-out (or its flat-lay, once made); null once cleaned up.
  final AssistantImage? image;

  /// The garment it became.
  final int? garmentId;

  const AssistantGarmentDraft({
    required this.id,
    required this.status,
    this.name,
    this.category,
    this.image,
    this.garmentId,
  });

  static AssistantGarmentDraft? fromJson(Map<String, dynamic> json) {
    final id = _int(json['id']);
    if (id == null) return null;
    return AssistantGarmentDraft(
      id: id,
      status: AssistantGarmentDraftStatus.fromApiValue(json['status']),
      name: _nonEmpty(json['name']),
      category: _nonEmpty(json['category']),
      image: AssistantImage.fromJson(
        json['image_url'],
        json['image_cache_key'],
      ),
      garmentId: _int(json['garment_id']),
    );
  }
}

/// `GET /garment-drafts/{id}`: what Garment Details' add mode starts from.
class AssistantGarmentDraftDetail {
  final AssistantGarmentDraft draft;

  /// The analysis, in analyze-instant's shape.
  final Map<String, dynamic> metadata;
  final String? analysisToken;

  /// Set while a flat-lay can still be offered.
  final String? flatLayToken;

  const AssistantGarmentDraftDetail({
    required this.draft,
    this.metadata = const {},
    this.analysisToken,
    this.flatLayToken,
  });

  static AssistantGarmentDraftDetail? fromJson(Map<String, dynamic> json) {
    final draft = AssistantGarmentDraft.fromJson(json);
    if (draft == null) return null;
    return AssistantGarmentDraftDetail(
      draft: draft,
      metadata: _map(json['metadata']) ?? const {},
      analysisToken: _nonEmpty(json['analysis_token']),
      flatLayToken: _nonEmpty(json['flat_lay_token']),
    );
  }
}

class AssistantGarmentDraftCard extends AssistantCard {
  final AssistantGarmentDraft draft;
  const AssistantGarmentDraftCard(this.draft);
}

class AssistantPendingActionCard extends AssistantCard {
  final AssistantAction action;

  /// What the action produced once it succeeded (try-on photo, suggested
  /// garments, a navigate button…).
  final List<AssistantCard> resultCards;

  const AssistantPendingActionCard({
    required this.action,
    this.resultCards = const [],
  });
}

/// `POST /actions/{id}/confirm` and `/cancel`.
class AssistantActionOutcome {
  final AssistantAction action;
  final List<AssistantCard> cards;

  const AssistantActionOutcome({required this.action, this.cards = const []});

  static AssistantActionOutcome? fromJson(Map<String, dynamic> json) {
    final action = _map(json['action']);
    final parsed = action == null ? null : AssistantAction.fromJson(action);
    if (parsed == null) return null;
    return AssistantActionOutcome(
      action: parsed,
      cards: AssistantCard.listFromJson(json['cards']),
    );
  }
}

/// One event of a reply stream. Always [AssistantMessageStart] first and
/// [AssistantMessageEnd] last.
sealed class AssistantStreamEvent {
  const AssistantStreamEvent();

  /// Null for an event this build doesn't know, or one it can't use.
  static AssistantStreamEvent? fromSse(String name, Map<String, dynamic> data) {
    switch (name) {
      case 'message_start':
        final messageId = _int(data['message_id']);
        if (messageId == null) return null;
        return AssistantMessageStart(
          conversationId: _int(data['conversation_id']),
          userMessageId: _int(data['user_message_id']),
          messageId: messageId,
          pointsCharged: _int(data['points_charged']) ?? 0,
          freeLeftToday: _int(data['free_left_today']),
          replay: data['replay'] == true,
        );
      case 'text_delta':
        final text = _string(data['text']);
        return text == null || text.isEmpty ? null : AssistantTextDelta(text);
      case 'tool_status':
        return AssistantToolStatus(
          tool: _string(data['tool']),
          label: _nonEmpty(data['label']),
        );
      case 'card':
        final card = AssistantCard.fromJson(data);
        return card == null ? null : AssistantCardEvent(card);
      case 'error':
        return AssistantStreamError(
          errorCode: _nonEmpty(data['error_code']),
          message: _nonEmpty(data['message']),
          refunded: data['refunded'] == true,
        );
      case 'message_end':
        return AssistantMessageEnd(
          messageId: _int(data['message_id']),
          status: AssistantMessageStatus.fromApiValue(data['status']),
          pointsCharged: _int(data['points_charged']) ?? 0,
          freeLeftToday: _int(data['free_left_today']),
          errorCode: _nonEmpty(data['error_code']),
        );
    }
    return null;
  }
}

class AssistantMessageStart extends AssistantStreamEvent {
  final int? conversationId;
  final int? userMessageId;
  final int messageId;
  final int pointsCharged;
  final int? freeLeftToday;

  /// The stored reply of a resent `client_message_id`, not a new one.
  final bool replay;

  const AssistantMessageStart({
    this.conversationId,
    this.userMessageId,
    required this.messageId,
    this.pointsCharged = 0,
    this.freeLeftToday,
    this.replay = false,
  });
}

class AssistantTextDelta extends AssistantStreamEvent {
  final String text;
  const AssistantTextDelta(this.text);
}

/// Progress ("checking your closet…"), shown until the next event.
class AssistantToolStatus extends AssistantStreamEvent {
  final String? tool;
  final String? label;
  const AssistantToolStatus({this.tool, this.label});
}

class AssistantCardEvent extends AssistantStreamEvent {
  final AssistantCard card;
  const AssistantCardEvent(this.card);
}

/// A failure mid-reply; [AssistantMessageEnd] still follows.
class AssistantStreamError extends AssistantStreamEvent {
  final String? errorCode;

  /// Already in the user's language.
  final String? message;

  /// Nothing was shown, so the message wasn't counted or charged.
  final bool refunded;

  const AssistantStreamError({
    this.errorCode,
    this.message,
    this.refunded = false,
  });
}

class AssistantMessageEnd extends AssistantStreamEvent {
  final int? messageId;
  final AssistantMessageStatus status;
  final int pointsCharged;
  final int? freeLeftToday;
  final String? errorCode;

  const AssistantMessageEnd({
    this.messageId,
    required this.status,
    this.pointsCharged = 0,
    this.freeLeftToday,
    this.errorCode,
  });
}
