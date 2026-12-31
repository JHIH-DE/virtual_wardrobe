import 'dart:async';

import 'package:uwearis/core/services/api_exception.dart';
import 'package:uwearis/core/services/assistant_service.dart';
import 'package:uwearis/data/assistant.dart';

typedef AssistantSend = ({
  int conversationId,
  String text,
  String clientMessageId,
});

AssistantMessage assistantMessage(
  int id,
  AssistantRole role, {
  String text = 'text',
  AssistantMessageStatus status = AssistantMessageStatus.complete,
  String? clientMessageId,
  int? replyTo,
  List<AssistantAttachment> attachments = const [],
  DateTime? createdAt,
}) => AssistantMessage(
  id: id,
  role: role,
  text: text,
  status: status,
  clientMessageId: clientMessageId,
  replyToMessageId: replyTo,
  attachments: attachments,
  createdAt: createdAt,
);

AssistantAction assistantAction(
  int id, {
  AssistantActionStatus status = AssistantActionStatus.pending,
  AssistantActionKind? kind = AssistantActionKind.tryOn,
  int points = 20,
  String? errorCode,
  Map<String, dynamic>? result,
}) => AssistantAction(
  id: id,
  kind: kind,
  summary: 'Try on: white shirt + jeans',
  points: points,
  status: status,
  errorCode: errorCode,
  result: result,
);

/// A reply proposing [action], with [resultCards] once it ran.
AssistantMessage assistantActionMessage(
  int id,
  AssistantAction action, {
  List<AssistantCard> resultCards = const [],
}) => AssistantMessage(
  id: id,
  role: AssistantRole.model,
  text: 'Shall I?',
  status: AssistantMessageStatus.complete,
  cards: [AssistantPendingActionCard(action: action, resultCards: resultCards)],
);

ApiException assistantApiError(int status, String code) =>
    ApiException(statusCode: status, errorCode: code, message: 'x');

const assistantStart = AssistantMessageStart(
  conversationId: 100,
  userMessageId: 10,
  messageId: 11,
  freeLeftToday: 9,
);

const assistantEnd = AssistantMessageEnd(
  messageId: 11,
  status: AssistantMessageStatus.complete,
  freeLeftToday: 9,
);

/// An [AssistantService] answering from memory.
class FakeAssistantService extends AssistantService {
  final conversations = <AssistantConversation>[];

  /// Each conversation's messages, oldest first.
  final stored = <int, List<AssistantMessage>>{};
  final sends = <AssistantSend>[];

  /// What each of [sends] carried besides its text.
  final sentAttachments = <List<AssistantAttachment>>[];
  final created = <int>[];
  final messageReads = <({int conversationId, int? beforeId})>[];

  /// The reply to the n-th send (1-based).
  Stream<AssistantStreamEvent> Function(int n, AssistantSend send) onSend =
      (_, _) => Stream.fromIterable(const [assistantStart, assistantEnd]);

  Future<AssistantConversation> Function()? onCreate;

  /// Runs before a messages read answers; throw to fail it.
  void Function()? onGetMessages;

  final confirms = <({int actionId, String key, String? timezone})>[];
  final cancels = <int>[];

  /// The answer to the n-th confirm (1-based); succeeds by default.
  Future<AssistantActionOutcome> Function(int n, int actionId) onConfirm =
      (_, id) async => AssistantActionOutcome(
        action: assistantAction(id, status: AssistantActionStatus.succeeded),
      );

  Future<AssistantActionOutcome> Function(int actionId) onCancel = (id) async =>
      AssistantActionOutcome(
        action: assistantAction(id, status: AssistantActionStatus.cancelled),
      );

  /// Paths of the photos uploaded, failed ones included.
  final uploads = <String>[];

  /// The answer to the n-th upload (1-based): image n by default.
  Future<AssistantPhotoAttachment> Function(int n, String path) onUpload =
      (n, path) async => AssistantPhotoAttachment.uploaded(id: n, path: path);

  /// The attachments of each suggestions read.
  final suggestionReads = <List<AssistantAttachment>>[];
  final suggestionWeather = <AssistantSuggestionWeather?>[];

  /// The answer to the n-th suggestions read (1-based); none by default.
  Future<List<AssistantSuggestion>> Function(int n) onSuggestions = (_) async =>
      const [];

  /// Whether the n-th read says a photo is still being looked at.
  bool Function(int n) imagesPending = (_) => false;

  @override
  Future<AssistantSuggestions> getSuggestions({
    List<AssistantAttachment> attachments = const [],
    String? timezone,
    AssistantSuggestionWeather? weather,
    double? latitude,
    double? longitude,
  }) async {
    suggestionReads.add(attachments);
    suggestionWeather.add(weather);
    final n = suggestionReads.length;
    return (items: await onSuggestions(n), imagesPending: imagesPending(n));
  }

  final draftReads = <int>[];
  Future<AssistantGarmentDraftDetail> Function(int draftId)? onGetDraft;

  @override
  Future<AssistantPhotoAttachment> uploadPhoto(String localPath) {
    uploads.add(localPath);
    return onUpload(uploads.length, localPath);
  }

  @override
  Future<AssistantGarmentDraftDetail> getGarmentDraft(int draftId) {
    draftReads.add(draftId);
    return onGetDraft!(draftId);
  }

  @override
  Future<AssistantConversationPage> getConversations({
    int page = 1,
    int size = 20,
    String query = '',
  }) async => AssistantConversationPage(
    items: conversations.take(size).toList(),
    total: conversations.length,
    page: page,
    size: size,
  );

  @override
  Future<AssistantMessagePage> getMessages(
    int conversationId, {
    int? beforeId,
    int limit = 30,
  }) async {
    onGetMessages?.call();
    messageReads.add((conversationId: conversationId, beforeId: beforeId));
    final newestFirst = (stored[conversationId] ?? const []).reversed
        .where((m) => beforeId == null || m.id < beforeId)
        .toList();
    return AssistantMessagePage(
      items: newestFirst.take(limit).toList(),
      hasMore: newestFirst.length > limit,
    );
  }

  @override
  Future<AssistantConversation> createConversation() async {
    if (onCreate != null) return onCreate!();
    final id = 100 + created.length;
    created.add(id);
    return AssistantConversation(id: id);
  }

  @override
  Stream<AssistantStreamEvent> sendMessage({
    required int conversationId,
    required String text,
    required String clientMessageId,
    List<AssistantAttachment> attachments = const [],
    String? timezone,
    double? latitude,
    double? longitude,
  }) {
    final send = (
      conversationId: conversationId,
      text: text,
      clientMessageId: clientMessageId,
    );
    sends.add(send);
    sentAttachments.add(attachments);
    return onSend(sends.length, send);
  }

  @override
  Future<AssistantActionOutcome> confirmAction(
    int actionId, {
    required String idempotencyKey,
    String? timezone,
  }) {
    confirms.add((actionId: actionId, key: idempotencyKey, timezone: timezone));
    return onConfirm(confirms.length, actionId);
  }

  @override
  Future<AssistantActionOutcome> cancelAction(int actionId) {
    cancels.add(actionId);
    return onCancel(actionId);
  }
}
