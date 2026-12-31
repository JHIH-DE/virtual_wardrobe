import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/assistant.dart';
import '../config/app_config.dart';
import '../utils/debug_log.dart';
import '../utils/sse_parser.dart';
import 'api_exception.dart';
import 'base_service.dart';
import 'points_service.dart';

/// A reply stream that broke before its `message_end` (no data for
/// [AssistantService.replyIdleTimeout], a dropped connection, the body
/// ending early). The reply may still be stored: read the conversation
/// again, or resend with the same `client_message_id` for its replay.
class AssistantReplyInterruptedException implements Exception {
  /// Null when it broke before `message_start`.
  final int? messageId;
  const AssistantReplyInterruptedException(this.messageId);

  @override
  String toString() =>
      'AssistantReplyInterruptedException(messageId: $messageId)';
}

/// `/assistant` (backend docs/requirements/assistant_api.md).
class AssistantService with BaseService {
  static final String _baseUrl = '${AppConfig.fullApiUrl}/assistant';

  /// The backend pings every 15s while a reply runs (up to ~90s).
  static const replyIdleTimeout = Duration(seconds: 45);

  /// A confirmed try-on renders before the reply (~15–30s), like the
  /// app's own try-on request.
  static const confirmTimeout = Duration(seconds: 180);

  static const _timeout = Duration(seconds: 15);

  /// Fails with `503 FEATURE_DISABLED` while the assistant is switched off.
  Future<AssistantConversation> createConversation() async {
    debugLog('--- createConversation ---');
    final uri = Uri.parse('$_baseUrl/conversations');
    final res = await withAuth(
      (token) => http.post(uri, headers: authHeaders(token)).timeout(_timeout),
    );
    final conversation = AssistantConversation.fromJson(
      _data(res, op: 'createConversation'),
    );
    if (conversation == null) throw _invalid(res);
    return conversation;
  }

  static const conversationNotFound = 'ASSISTANT_CONVERSATION_NOT_FOUND';

  /// The backend's limits, in code points.
  static const maxSearchLength = 100;
  static const maxTitleLength = 60;

  /// Most recently active first. [query] keeps those whose title or own
  /// messages contain it; blank means all.
  Future<AssistantConversationPage> getConversations({
    int page = 1,
    int size = 20,
    String query = '',
  }) async {
    debugLog('--- getConversations: page=$page size=$size ---');
    final uri = Uri.parse('$_baseUrl/conversations').replace(
      queryParameters: {
        'page': '$page',
        'size': '$size',
        if (query.isNotEmpty) 'q': query,
      },
    );
    final res = await withAuth(
      (token) => http.get(uri, headers: authHeaders(token)).timeout(_timeout),
      retryOnTimeout: true,
    );
    return AssistantConversationPage.fromJson(
      _data(res, op: 'getConversations'),
    );
  }

  /// Newest first; the next (older) page is [AssistantMessagePage.nextBeforeId].
  /// Card image URLs are signed afresh on every read.
  Future<AssistantMessagePage> getMessages(
    int conversationId, {
    int? beforeId,
    int limit = 30,
  }) async {
    debugLog(
      '--- getMessages: conversation=$conversationId before=$beforeId ---',
    );
    final uri = Uri.parse('$_baseUrl/conversations/$conversationId/messages')
        .replace(
          queryParameters: {
            'limit': '$limit',
            if (beforeId != null) 'before_id': '$beforeId',
          },
        );
    final res = await withAuth(
      (token) => http.get(uri, headers: authHeaders(token)).timeout(_timeout),
      retryOnTimeout: true,
    );
    return AssistantMessagePage.fromJson(_data(res, op: 'getMessages'));
  }

  /// Keeps the conversation's `updated_at`, so its place in the list.
  Future<AssistantConversation> renameConversation(
    int conversationId, {
    required String title,
  }) async {
    debugLog('--- renameConversation: conversation=$conversationId ---');
    final uri = Uri.parse('$_baseUrl/conversations/$conversationId');
    final res = await withAuth(
      (token) => http
          .patch(
            uri,
            headers: authHeaders(token),
            body: jsonEncode({'title': title}),
          )
          .timeout(_timeout),
      retryOnTimeout: true,
    );
    final conversation = AssistantConversation.fromJson(
      _data(res, op: 'renameConversation'),
    );
    if (conversation == null) throw _invalid(res);
    return conversation;
  }

  Future<void> deleteConversation(int conversationId) async {
    debugLog('--- deleteConversation: conversation=$conversationId ---');
    await deleteIdempotent(
      Uri.parse('$_baseUrl/conversations/$conversationId'),
      op: 'deleteConversation',
      goneErrorCode: conversationNotFound,
    );
  }

  static const imageNotFound = 'ASSISTANT_IMAGE_NOT_FOUND';

  /// Uploads a photo about to be sent: init → PUT → complete, all in the
  /// session it started in. Free, and nothing is analysed. One that never
  /// goes out in a message is cleaned up by the backend.
  Future<AssistantPhotoAttachment> uploadPhoto(String localPath) async {
    debugLog('--- uploadPhoto ---');
    final ensureSession = sessionGuard();
    final initRes = await withAuth(
      (token) => http
          .post(
            Uri.parse('$_baseUrl/images/init-upload'),
            headers: authHeaders(token),
            body: jsonEncode({'content_type': 'image/jpeg'}),
          )
          .timeout(_timeout),
    );
    final init = InitUploadResult.fromJson(
      _data(initRes, op: 'initAssistantImage'),
    );
    ensureSession();
    await putJpegToSignedUrl(init.uploadUrl, localPath);
    ensureSession();
    // Safe to resend: the backend answers the same object with the same image.
    final res = await withAuth(
      (token) => http
          .post(
            Uri.parse('$_baseUrl/images/complete'),
            headers: authHeaders(token),
            body: jsonEncode({'object_name': init.objectName}),
          )
          .timeout(const Duration(seconds: 30)),
      retryOnTimeout: true,
    );
    final photo = AssistantPhotoAttachment.fromJson(
      _data(res, op: 'completeAssistantImage'),
      path: localPath,
    );
    if (photo == null) throw _invalid(res);
    return photo;
  }

  static const maxSuggestions = 4;
  static const _maxPlaceLength = 100;

  // Out of reach of real image ids, one of which could be the user's own.
  static const _photoStandInId = 0x7FFFFFFF;

  /// Questions to offer about [attachments], or without any to open a
  /// conversation with, in display order. Free,
  /// and works while the assistant is switched off. [weather] takes the
  /// position's place: with neither, the backend uses the profile's.
  Future<AssistantSuggestions> getSuggestions({
    List<AssistantAttachment> attachments = const [],
    String? timezone,
    AssistantSuggestionWeather? weather,
    double? latitude,
    double? longitude,
  }) async {
    debugLog('--- getSuggestions: attachments=${attachments.length} ---');
    final place = weather?.place;
    final hasPosition =
        weather == null && latitude != null && longitude != null;
    final body = jsonEncode({
      if (attachments.isNotEmpty)
        'attachments': [
          // A photo not uploaded yet still counts, under an id of its own.
          for (final (i, a) in attachments.indexed)
            if (a is AssistantPhotoAttachment && a.id == null)
              {'type': AssistantPhotoAttachment.type, 'id': _photoStandInId - i}
            else
              ?a.toJson(),
        ],
      'timezone': ?timezone,
      if (weather != null)
        'weather': {
          'place': place != null && place.runes.length <= _maxPlaceLength
              ? place
              : null,
          'min_c': weather.minC,
          'max_c': weather.maxC,
        },
      if (hasPosition) 'latitude': _round2(latitude),
      if (hasPosition) 'longitude': _round2(longitude),
    });
    final res = await withAuth(
      (token) => http
          .post(
            Uri.parse('$_baseUrl/suggestions'),
            headers: authHeaders(token),
            body: body,
          )
          .timeout(_timeout),
    );
    final data = _data(res, op: 'getSuggestions');
    return (
      items: AssistantSuggestion.listFromJson(
        data['suggestions'],
      ).take(maxSuggestions).toList(),
      imagesPending: data['images_pending'] == true,
    );
  }

  static const garmentDraftNotFound = 'ASSISTANT_GARMENT_DRAFT_NOT_FOUND';
  static const garmentDraftExpired = 'ASSISTANT_GARMENT_DRAFT_EXPIRED';

  Future<AssistantGarmentDraftDetail> getGarmentDraft(int draftId) async {
    debugLog('--- getGarmentDraft: draft=$draftId ---');
    final uri = Uri.parse('$_baseUrl/garment-drafts/$draftId');
    final res = await withAuth(
      (token) => http.get(uri, headers: authHeaders(token)).timeout(_timeout),
      retryOnTimeout: true,
    );
    final detail = AssistantGarmentDraftDetail.fromJson(
      _data(res, op: 'getGarmentDraft'),
    );
    if (detail == null) throw _invalid(res);
    return detail;
  }

  /// Sends one message and streams the reply.
  ///
  /// [clientMessageId] is one per message: a resend of the same message
  /// (after a lost connection) reuses it and gets the stored reply replayed,
  /// uncharged. A user's Retry is a new message with a new id, since a
  /// replay repeats a stored failure too.
  ///
  /// Errors before the first event: [ApiException] (402 / 404 / 409 /
  /// 422 / 429 / 503), `AuthExpiredException`, [SessionChangedException],
  /// or the transport's own. Once the stream is open, a break before
  /// [AssistantMessageEnd] is [AssistantReplyInterruptedException]. The
  /// stream ends after [AssistantMessageEnd]; cancelling it closes the
  /// connection, and the backend stops the reply soon after.
  Stream<AssistantStreamEvent> sendMessage({
    required int conversationId,
    required String text,
    required String clientMessageId,
    List<AssistantAttachment> attachments = const [],
    String? timezone,
    double? latitude,
    double? longitude,
  }) async* {
    debugLog('--- sendMessage: conversation=$conversationId ---');
    final uri = Uri.parse('$_baseUrl/conversations/$conversationId/messages');
    final hasPosition = latitude != null && longitude != null;
    final body = jsonEncode({
      'text': text,
      'client_message_id': clientMessageId,
      if (attachments.isNotEmpty)
        'attachments': [for (final a in attachments) ?a.toJson()],
      'timezone': ?timezone,
      if (hasPosition) 'latitude': _round2(latitude),
      if (hasPosition) 'longitude': _round2(longitude),
    });
    try {
      final reply = await withAuthStreamed(
        (token) => http.Request('POST', uri)
          ..headers.addAll(authHeaders(token))
          ..headers['Accept'] = 'text/event-stream'
          ..body = body,
        idleTimeout: replyIdleTimeout,
      );
      final error = reply.error;
      if (error != null) {
        decodeMap(error, op: 'sendMessage');
        throw _invalid(error);
      }

      int? messageId;
      var ended = false;
      try {
        await for (final sse in parseSse(reply.body)) {
          final data = _decodeEventData(sse.data);
          if (data == null) continue;
          final event = AssistantStreamEvent.fromSse(sse.name, data);
          if (event == null) continue;
          if (event is AssistantMessageStart) messageId = event.messageId;
          yield event;
          if (event is AssistantMessageEnd) {
            ended = true;
            break;
          }
        }
      } on SessionChangedException {
        rethrow;
      } on Exception catch (e) {
        debugLog('sendMessage: stream broke (${e.runtimeType})');
        throw AssistantReplyInterruptedException(messageId);
      }
      if (!ended) {
        debugLog('sendMessage: stream ended without message_end');
        throw AssistantReplyInterruptedException(messageId);
      }
    } finally {
      // A reply may be charged, or refunded after a failure.
      PointsService.notifyBalanceChanged();
    }
  }

  /// Runs a proposed action. [idempotencyKey] is one per tap of Confirm and
  /// is reused by that tap's retries (a lost reply, a relaunch), so the
  /// action runs and charges at most once. A lost reply is a
  /// [TimeoutException] / transport error: the outcome is unknown, keep the
  /// key. A failure the backend answers (402, `BASE_MODEL_REQUIRED`, …)
  /// leaves the action `failed`; trying again takes a new key.
  Future<AssistantActionOutcome> confirmAction(
    int actionId, {
    required String idempotencyKey,
    String? timezone,
  }) async {
    debugLog('--- confirmAction: action=$actionId ---');
    final uri = Uri.parse('$_baseUrl/actions/$actionId/confirm');
    try {
      final res = await withAuth(
        (token) => http
            .post(
              uri,
              headers: {
                ...authHeaders(token),
                'Idempotency-Key': idempotencyKey,
              },
              body: jsonEncode({'timezone': ?timezone}),
            )
            .timeout(confirmTimeout),
      );
      return _outcome(res, op: 'confirmAction');
    } finally {
      PointsService.notifyBalanceChanged();
    }
  }

  /// Cancelling an already-cancelled action succeeds; one that ran or is
  /// running is `409 ASSISTANT_ACTION_ALREADY_HANDLED`.
  Future<AssistantActionOutcome> cancelAction(int actionId) async {
    debugLog('--- cancelAction: action=$actionId ---');
    final uri = Uri.parse('$_baseUrl/actions/$actionId/cancel');
    final res = await withAuth(
      (token) => http.post(uri, headers: authHeaders(token)).timeout(_timeout),
      retryOnTimeout: true,
    );
    return _outcome(res, op: 'cancelAction');
  }

  AssistantActionOutcome _outcome(http.Response res, {required String op}) {
    final outcome = AssistantActionOutcome.fromJson(_data(res, op: op));
    if (outcome == null) throw _invalid(res);
    return outcome;
  }

  Map<String, dynamic> _data(http.Response res, {required String op}) {
    final data = decodeMap(res, op: op)['data'];
    if (data is! Map<String, dynamic>) {
      debugLog('$op: response missing data object');
      throw _invalid(res);
    }
    return data;
  }

  static ApiException _invalid(http.Response res) =>
      ApiException(statusCode: res.statusCode, message: 'Invalid response');

  static Map<String, dynamic>? _decodeEventData(String data) {
    try {
      final decoded = jsonDecode(data);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  /// The backend only needs the weather's area.
  static double _round2(double value) => (value * 100).round() / 100;
}
