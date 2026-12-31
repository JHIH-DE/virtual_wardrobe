import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../data/assistant.dart';
import '../services/api_exception.dart';
import '../services/assistant_service.dart';
import '../services/auth_handler.dart';
import '../services/auth_storage.dart';
import '../services/base_service.dart';
import '../services/garment_service.dart';
import '../services/outfit_service.dart';
import '../utils/debug_log.dart';
import '../utils/idempotency_key.dart';
import 'daily_outfit_provider.dart';
import 'garments_provider.dart';
import 'locale_provider.dart';
import 'outfit_pins_provider.dart';
import 'outfits_provider.dart';
import 'trip_detail_provider.dart';
import 'weather_provider.dart';

/// What the phone tells the backend about "today" and the weather's place.
typedef AssistantDeviceContext = ({
  String? timezone,
  double? latitude,
  double? longitude,
});

/// The conversation on the assistant page and its reply in flight.
class AssistantChatState {
  /// Whether the first load has finished (with or without a conversation).
  final bool loaded;
  final bool loading;

  /// The first load's failure; the page offers Retry.
  final Object? loadError;

  /// Null until the first message of a new conversation creates it.
  final int? conversationId;

  /// Oldest first. A message the backend hasn't stored yet has a negative id.
  final List<AssistantMessage> messages;
  final bool hasOlder;
  final bool loadingOlder;

  /// A message is being sent or its reply streamed: one at a time.
  final bool replying;

  /// Progress of the reply in flight ("checking your closet…").
  final String? toolStatus;

  /// The backend switched the assistant off (`FEATURE_DISABLED`): old
  /// messages stay readable, nothing can be sent.
  final bool disabled;

  /// Today's free messages left, from the last reply; null before one.
  final int? freeLeftToday;

  /// The last send's failure (an [ApiException], `AuthExpiredException`,
  /// a transport error), for the page to show once.
  final Object? sendError;

  /// Proposed actions being confirmed or cancelled, by id.
  final Set<int> actionsInFlight;

  /// The last confirm / cancel failure of an action, by id, shown on its
  /// card until it is tried again.
  final Map<int, Object> actionErrors;

  const AssistantChatState({
    this.loaded = false,
    this.loading = false,
    this.loadError,
    this.conversationId,
    this.messages = const [],
    this.hasOlder = false,
    this.loadingOlder = false,
    this.replying = false,
    this.toolStatus,
    this.disabled = false,
    this.freeLeftToday,
    this.sendError,
    this.actionsInFlight = const {},
    this.actionErrors = const {},
  });

  bool get isEmpty => messages.isEmpty;

  /// Its messages have been read, so [isEmpty] is known.
  bool get isRead => loaded && !loading;

  bool get isBlank => isRead && isEmpty;

  AssistantChatState copyWith({
    bool? loaded,
    bool? loading,
    Object? loadError,
    bool clearLoadError = false,
    int? conversationId,
    List<AssistantMessage>? messages,
    bool? hasOlder,
    bool? loadingOlder,
    bool? replying,
    String? toolStatus,
    bool clearToolStatus = false,
    bool? disabled,
    int? freeLeftToday,
    Object? sendError,
    bool clearSendError = false,
    Set<int>? actionsInFlight,
    Map<int, Object>? actionErrors,
  }) {
    return AssistantChatState(
      loaded: loaded ?? this.loaded,
      loading: loading ?? this.loading,
      loadError: clearLoadError ? null : (loadError ?? this.loadError),
      conversationId: conversationId ?? this.conversationId,
      messages: messages ?? this.messages,
      hasOlder: hasOlder ?? this.hasOlder,
      loadingOlder: loadingOlder ?? this.loadingOlder,
      replying: replying ?? this.replying,
      toolStatus: clearToolStatus ? null : (toolStatus ?? this.toolStatus),
      disabled: disabled ?? this.disabled,
      freeLeftToday: freeLeftToday ?? this.freeLeftToday,
      sendError: clearSendError ? null : (sendError ?? this.sendError),
      actionsInFlight: actionsInFlight ?? this.actionsInFlight,
      actionErrors: actionErrors ?? this.actionErrors,
    );
  }
}

final assistantChatProvider =
    NotifierProvider<AssistantChatNotifier, AssistantChatState>(
      AssistantChatNotifier.new,
    );

/// Kept alive with the app, not the page: a reply keeps streaming after the
/// user leaves the assistant, and only [stopReply] stops it.
class AssistantChatNotifier extends Notifier<AssistantChatState> {
  static const maxMessageLength = 2000;
  static const maxAttachments = 6;
  static const pageSize = 30;

  @visibleForTesting
  static AssistantService Function() service = AssistantService.new;

  @visibleForTesting
  static Future<AssistantDeviceContext> Function() readDeviceContext =
      _readDeviceContext;

  /// Before the one automatic resend after `503 ASSISTANT_BUSY`.
  @visibleForTesting
  static Duration busyRetryDelay = const Duration(seconds: 2);

  /// Before re-reading the conversation after a reply broke off, so the
  /// backend has stopped it and stored what it had.
  @visibleForTesting
  static Duration resyncDelay = const Duration(seconds: 1);

  /// Between re-reads of the conversation while a confirmed action runs
  /// elsewhere (a try-on takes 15–30 s).
  @visibleForTesting
  static Duration actionPollInterval = const Duration(seconds: 5);

  /// Re-reads before giving up on following a running action; the next
  /// resume or visit reads it again.
  static const actionPollLimit = 36;

  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  // Bumped by dispose (a sign-in) and by every switch of conversation, so
  // work started for another build or conversation writes nothing.
  int _epoch = 0;
  int _nextLocalId = 0;
  StreamSubscription<AssistantStreamEvent>? _reply;

  // Completes when the reply stream ends or is cancelled (a cancelled
  // subscription never reports done).
  Completer<void>? _streamDone;

  // Bumped only by dispose (a sign-in). An action's outcome outlives a
  // switch of conversation (its providers still need refreshing), not a
  // sign-in.
  int _generation = 0;

  // A confirm's key, kept while its outcome is unknown so the next tap
  // replays that attempt instead of running the action again.
  final Map<int, ({String key, DateTime madeAt})> _confirmKeys = {};

  // Actions whose run is being followed by re-reading the conversation.
  final Set<int> _watchedActions = {};

  // Photos being uploaded, by path: a message sent meanwhile waits for them
  // instead of uploading them again.
  final Map<String, Future<AssistantPhotoAttachment?>> _photoUploads = {};

  // Completes with the last of them, whatever its outcome.
  Future<void> _uploadQueue = Future.value();

  @override
  AssistantChatState build() {
    ref.onDispose(() {
      _generation++;
      _confirmKeys.clear();
      _watchedActions.clear();
      _photoUploads.clear();
      _uploadQueue = Future.value();
      _epoch++;
      _reply?.cancel();
      _reply = null;
    });
    return const AssistantChatState();
  }

  bool _isCurrent(int epoch) => epoch == _epoch && ref.mounted;

  /// Opens the most recently active conversation, once.
  Future<void> ensureLoaded() async {
    if (state.loaded || state.loading) return;
    await _loadLatest();
  }

  /// Lets the next message try again after a pause: there is no way to ask
  /// whether the backend switched the assistant back on, and a send that is
  /// still refused pauses it again.
  void clearPause() {
    if (state.disabled) state = state.copyWith(disabled: false);
  }

  /// Retry after a failed first load.
  Future<void> reload() => _loadLatest();

  Future<void> _loadLatest() async {
    final epoch = ++_epoch;
    state = state.copyWith(loading: true, clearLoadError: true);
    try {
      final page = await service().getConversations(size: 1);
      if (!_isCurrent(epoch)) return;
      final latest = page.items.isEmpty ? null : page.items.first;
      if (latest == null) {
        state = const AssistantChatState(loaded: true);
        return;
      }
      await _openMessages(latest.id, epoch);
    } on SessionChangedException {
      return;
    } catch (e) {
      debugLog('assistant: load failed (${e.runtimeType})');
      if (_isCurrent(epoch)) {
        state = state.copyWith(loading: false, loadError: e);
      }
    }
  }

  /// From the history page. A reply in flight is stopped.
  Future<void> openConversation(int conversationId) async {
    await _cancelReply();
    final epoch = ++_epoch;
    state = AssistantChatState(loading: true, conversationId: conversationId);
    try {
      await _openMessages(conversationId, epoch);
    } on SessionChangedException {
      return;
    } catch (e) {
      debugLog('assistant: open failed (${e.runtimeType})');
      if (_isCurrent(epoch)) {
        state = state.copyWith(loading: false, loadError: e);
      }
    }
  }

  /// A blank conversation, created on the backend by its first message.
  Future<void> startNewConversation() async {
    await _cancelReply();
    _epoch++;
    state = AssistantChatState(
      loaded: true,
      disabled: state.disabled,
      freeLeftToday: state.freeLeftToday,
      actionsInFlight: state.actionsInFlight,
    );
  }

  /// The history page deleted [conversationId]; a blank one replaces it here.
  Future<void> forgetConversation(int conversationId) async {
    if (state.conversationId == conversationId) await startNewConversation();
  }

  Future<void> _openMessages(int conversationId, int epoch) async {
    final page = await service().getMessages(conversationId, limit: pageSize);
    if (!_isCurrent(epoch)) return;
    state = AssistantChatState(
      loaded: true,
      conversationId: conversationId,
      messages: page.items.reversed.toList(),
      hasOlder: page.hasMore,
      disabled: state.disabled,
      freeLeftToday: state.freeLeftToday,
      actionsInFlight: state.actionsInFlight,
    );
  }

  Future<void> loadOlderMessages() async {
    final conversationId = state.conversationId;
    if (conversationId == null || !state.hasOlder || state.loadingOlder) {
      return;
    }
    final oldest = state.messages.where((m) => m.id > 0).firstOrNull;
    if (oldest == null) return;
    final epoch = _epoch;
    state = state.copyWith(loadingOlder: true);
    try {
      final page = await service().getMessages(
        conversationId,
        beforeId: oldest.id,
        limit: pageSize,
      );
      if (!_isCurrent(epoch)) return;
      final known = state.messages.map((m) => m.id).toSet();
      state = state.copyWith(
        loadingOlder: false,
        hasOlder: page.hasMore,
        messages: [
          ...page.items.reversed.where((m) => !known.contains(m.id)),
          ...state.messages,
        ],
      );
    } on SessionChangedException {
      return;
    } catch (e) {
      debugLog('assistant: older messages failed (${e.runtimeType})');
      if (_isCurrent(epoch)) state = state.copyWith(loadingOlder: false);
    }
  }

  /// Re-reads the open conversation (app resumed, a reply broke off), unless
  /// a reply is streaming into it now. Older pages already shown are kept.
  Future<void> syncConversation() async {
    final conversationId = state.conversationId;
    if (conversationId == null || state.replying) return;
    final epoch = _epoch;
    try {
      final page = await service().getMessages(conversationId, limit: pageSize);
      if (!_isCurrent(epoch) || state.replying) return;
      _applyLatestPage(page);
    } on SessionChangedException {
      return;
    } catch (e) {
      debugLog('assistant: sync failed (${e.runtimeType})');
    }
  }

  /// Replaces what the newest page covers; local messages the backend
  /// doesn't have (a send that failed before it was stored) stay last.
  void _applyLatestPage(AssistantMessagePage page) {
    final fresh = page.items.reversed.toList();
    final freshIds = fresh.map((m) => m.id).toSet();
    final freshClientIds = fresh
        .map((m) => m.clientMessageId)
        .whereType<String>()
        .toSet();
    final oldestFresh = fresh.isEmpty ? null : fresh.first.id;
    final older = state.messages.where(
      (m) =>
          m.id > 0 &&
          !freshIds.contains(m.id) &&
          (oldestFresh == null || m.id < oldestFresh),
    );
    final unsent = state.messages.where(
      (m) => m.id < 0 && !freshClientIds.contains(m.clientMessageId),
    );
    state = state.copyWith(
      messages: [...older, ...fresh, ...unsent],
      hasOlder: older.isNotEmpty ? state.hasOlder : page.hasMore,
    );
  }

  DateTime get today => DateUtils.dateOnly(now());

  /// Questions to offer about [attachments], or to open a conversation with.
  /// The backend words them in the profile's `locale`, so [apiLocale] (the
  /// displayed one's [LocaleNotifier.apiLocaleFor]) is pushed first.
  Future<AssistantSuggestions> getSuggestions(
    List<AssistantAttachment> attachments, {
    required String apiLocale,
  }) async {
    await ref.read(localeProvider.notifier).ensureBackendLocale(apiLocale);
    final device = await readDeviceContext();
    return service().getSuggestions(
      attachments: attachments,
      timezone: device.timezone,
      weather: attachments.isEmpty ? _todayWeather() : null,
      latitude: device.latitude,
      longitude: device.longitude,
    );
  }

  /// The reading Home already has, never a new one; null unless it was taken
  /// today.
  AssistantSuggestionWeather? _todayWeather() {
    if (!ref.exists(weatherProvider)) return null;
    final reading = ref.read(weatherProvider);
    // While loading or failed, the value may be the previous account's.
    if (reading.isLoading || reading.hasError) return null;
    final weather = reading.value;
    if (weather == null || !weather.hasWeeklyData) return null;
    final takenAt = DateTime.fromMillisecondsSinceEpoch(weather.timestamp);
    if (!DateUtils.isSameDay(takenAt, now())) return null;
    return (
      place: weather.backendPlace,
      minC: weather.weeklyLows.first,
      maxC: weather.weeklyHighs.first,
    );
  }

  /// Sends [text] and [attachments] as a new message. Ignored while a reply
  /// is in flight, when the assistant is switched off, or for text the
  /// backend would refuse.
  Future<void> sendMessage(
    String text, {
    List<AssistantAttachment> attachments = const [],
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > maxMessageLength) return;
    if (state.replying || state.disabled) return;
    final local = AssistantMessage(
      id: --_nextLocalId,
      role: AssistantRole.user,
      text: trimmed,
      attachments: attachments,
      status: AssistantMessageStatus.streaming,
      clientMessageId: newIdempotencyKey(),
      createdAt: now(),
    );
    state = state.copyWith(
      messages: [...state.messages, local],
      replying: true,
      clearSendError: true,
      clearToolStatus: true,
    );
    await _deliver(local, _epoch);
  }

  /// Sends a failed message again, attachments included, as a new one (a new
  /// `client_message_id`: a resend of the old one would replay its failure).
  /// [message] is a user message that was never answered, or a reply that
  /// failed; a local message that never reached the backend is replaced.
  Future<void> retryMessage(AssistantMessage message) async {
    if (state.replying || state.disabled) return;
    final question = message.role == AssistantRole.user
        ? message
        : _questionOf(message);
    if (question == null) return;
    if (message.id < 0) {
      state = state.copyWith(
        messages: state.messages.where((m) => m.id != message.id).toList(),
      );
    }
    await sendMessage(question.text, attachments: question.attachments);
  }

  /// Whether nothing sent with [message] (or with the question it replies
  /// to) is known to be gone: the backend refuses it otherwise.
  bool canResendAttachments(AssistantMessage message) {
    final question = message.role == AssistantRole.user
        ? message
        : _questionOf(message);
    return question?.attachments.every(
          (a) => a is! AssistantDeletedAttachment,
        ) ??
        true;
  }

  /// The question of a failed [message], to be written again. One the backend
  /// never stored leaves the conversation; its replacement will be sent.
  AssistantMessage? takeForEditing(AssistantMessage message) {
    final question = message.role == AssistantRole.user
        ? message
        : _questionOf(message);
    if (question != null && question.id < 0) {
      state = state.copyWith(
        messages: state.messages.where((m) => m.id != question.id).toList(),
      );
    }
    return question;
  }

  AssistantMessage? _questionOf(AssistantMessage reply) {
    final id = reply.replyToMessageId;
    if (id != null) {
      return state.messages.where((m) => m.id == id).firstOrNull;
    }
    final index = state.messages.indexOf(reply);
    for (var i = index - 1; i >= 0; i--) {
      if (state.messages[i].role == AssistantRole.user) {
        return state.messages[i];
      }
    }
    return null;
  }

  /// Stops the reply in flight. The backend stops it at its next step and
  /// keeps (and counts) what was already shown; the conversation is then
  /// read again to match.
  Future<void> stopReply() async {
    if (!state.replying) return;
    final unsent = state.messages
        .where((m) => m.id < 0 && m.status == AssistantMessageStatus.streaming)
        .lastOrNull;
    await _cancelReply();
    if (!ref.mounted) return;
    _resyncSoon(_epoch, unsent: unsent);
  }

  /// Ends the send in flight at whatever step it is (device context,
  /// creating the conversation, streaming). Its later steps write nothing.
  Future<void> _cancelReply() async {
    if (!state.replying) return;
    final reply = _reply;
    final done = _streamDone;
    _reply = null;
    _streamDone = null;
    _epoch++;
    if (done != null && !done.isCompleted) done.complete();
    // A message the backend never confirmed stays as it is until the
    // re-read shows whether it got through.
    state = state.copyWith(
      replying: false,
      clearToolStatus: true,
      messages: [
        for (final m in state.messages)
          m.id > 0 && m.status == AssistantMessageStatus.streaming
              ? m.copyWith(status: AssistantMessageStatus.interrupted)
              : m,
      ],
    );
    // Closing the connection needn't hold up the screen.
    unawaited(reply?.cancel());
  }

  /// Uploads the photo at [path], or joins its upload under way. One at a
  /// time, a draft's and a message's alike: each has its own time limit,
  /// which photos sharing a slow connection would all miss. Null when it was
  /// no longer [wanted] by its turn.
  Future<AssistantPhotoAttachment?> uploadPhoto(
    String path, {
    required bool Function() wanted,
  }) {
    final running = _photoUploads[path];
    if (running != null) return running;
    late final Future<AssistantPhotoAttachment?> upload;
    upload = _uploadInTurn(path, _uploadQueue, wanted).whenComplete(() {
      if (identical(_photoUploads[path], upload)) {
        unawaited(_photoUploads.remove(path));
      }
    });
    _uploadQueue = upload.then((_) {}, onError: (_) {});
    return _photoUploads[path] = upload;
  }

  Future<AssistantPhotoAttachment?> _uploadInTurn(
    String path,
    Future<void> queue,
    bool Function() wanted,
  ) async {
    final session = AuthStorage.sessionEpoch;
    await queue;
    if (AuthStorage.sessionEpoch != session) throw SessionChangedException();
    return wanted() ? service().uploadPhoto(path) : null;
  }

  Future<void> _deliver(AssistantMessage local, int epoch) async {
    // Read now: one may land before this message gets to its photos.
    final underWay = Map.of(_photoUploads);
    var conversationId = state.conversationId;
    var recreated = false;
    var busyRetried = false;
    final device = await readDeviceContext();
    if (!_isCurrent(epoch)) return;
    if (local.attachments.any(_needsUpload)) {
      final (uploaded, error) = await _uploadPhotos(local, underWay, epoch);
      if (error is SessionChangedException || !_isCurrent(epoch)) return;
      local = uploaded;
      if (error != null) {
        _failSend(local, error);
        return;
      }
      state = state.copyWith(
        messages: [
          for (final m in state.messages) m.id == local.id ? local : m,
        ],
      );
    }
    while (true) {
      try {
        if (conversationId == null) {
          final created = await service().createConversation();
          if (!_isCurrent(epoch)) return;
          conversationId = created.id;
          state = state.copyWith(conversationId: conversationId);
        }
        await _stream(conversationId, local, device, epoch);
        return;
      } on SessionChangedException {
        return;
      } on ApiException catch (e) {
        if (!_isCurrent(epoch)) return;
        switch (e.errorCode) {
          case 'ASSISTANT_CONVERSATION_NOT_FOUND' when !recreated:
            // Deleted elsewhere: this message starts a new conversation.
            recreated = true;
            conversationId = null;
            state = AssistantChatState(
              loaded: true,
              messages: [local],
              replying: true,
              freeLeftToday: state.freeLeftToday,
            );
            continue;
          case 'ASSISTANT_BUSY' when !busyRetried:
            busyRetried = true;
            await Future<void>.delayed(busyRetryDelay);
            if (!_isCurrent(epoch)) return;
            continue;
        }
        _failSend(local, e);
        return;
      } on AssistantReplyInterruptedException {
        if (!_isCurrent(epoch)) return;
        _endReply();
        _resyncSoon(epoch, unsent: local);
        return;
      } catch (e) {
        if (!_isCurrent(epoch)) return;
        if (_isTransport(e) && conversationId != null) {
          // Whether the message got through is unknown: the backend's copy,
          // if any, shows on the re-read.
          _endReply(sendError: e);
          _resyncSoon(epoch, unsent: local);
          return;
        }
        _failSend(local, e);
        return;
      }
    }
  }

  static bool _needsUpload(AssistantAttachment a) =>
      a is AssistantPhotoAttachment && a.id == null;

  /// Uploads [message]'s new photos. One [underWay] is waited for, and tried
  /// again if that fails. The first failure (the error) ends it; those that
  /// got through keep their ids, so Retry doesn't send them again.
  Future<(AssistantMessage, Object?)> _uploadPhotos(
    AssistantMessage message,
    Map<String, Future<AssistantPhotoAttachment?>> underWay,
    int epoch,
  ) async {
    final attachments = [...message.attachments];
    Object? error;
    for (final (i, a) in message.attachments.indexed) {
      if (a is! AssistantPhotoAttachment || a.id != null) continue;
      try {
        var uploaded = await _landedUpload(underWay[a.path]);
        // Again when it joined one its draft gave up on.
        while (uploaded == null && _isCurrent(epoch)) {
          uploaded = await uploadPhoto(
            a.path!,
            wanted: () => _isCurrent(epoch),
          );
        }
        if (uploaded != null) attachments[i] = uploaded;
      } catch (e) {
        error = e;
        break;
      }
      if (!_isCurrent(epoch)) break;
    }
    return (message.copyWith(attachments: attachments), error);
  }

  /// Null when there is none, or it failed or was given up on.
  Future<AssistantPhotoAttachment?> _landedUpload(
    Future<AssistantPhotoAttachment?>? upload,
  ) async {
    try {
      return await upload;
    } on SessionChangedException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  static bool _isTransport(Object e) =>
      e is TimeoutException || e is http.ClientException || e is IOException;

  Future<void> _stream(
    int conversationId,
    AssistantMessage local,
    AssistantDeviceContext device,
    int epoch,
  ) {
    final done = _streamDone = Completer<void>();
    var userId = local.id;
    int? replyId;
    _reply = service()
        .sendMessage(
          conversationId: conversationId,
          text: local.text,
          clientMessageId: local.clientMessageId!,
          attachments: local.attachments,
          timezone: device.timezone,
          latitude: device.latitude,
          longitude: device.longitude,
        )
        .listen(
          (event) {
            if (!_isCurrent(epoch)) return;
            switch (event) {
              case AssistantMessageStart():
                final sentId = event.userMessageId ?? userId;
                replyId = event.messageId;
                final reply = AssistantMessage(
                  id: event.messageId,
                  role: AssistantRole.model,
                  text: '',
                  status: AssistantMessageStatus.streaming,
                  replyToMessageId: sentId,
                );
                state = state.copyWith(
                  freeLeftToday: event.freeLeftToday,
                  messages: [
                    for (final m in state.messages)
                      if (m.id == userId)
                        m.copyWith(
                          id: sentId,
                          status: AssistantMessageStatus.complete,
                          pointsCharged: event.pointsCharged,
                        )
                      else if (m.id != event.messageId)
                        m,
                    reply,
                  ],
                );
                userId = sentId;
              case AssistantTextDelta():
                _patchReply(
                  replyId,
                  (m) => m.copyWith(text: m.text + event.text),
                );
              case AssistantToolStatus():
                state = state.copyWith(toolStatus: event.label);
              case AssistantCardEvent():
                _patchReply(
                  replyId,
                  (m) => m.copyWith(cards: [...m.cards, event.card]),
                );
              case AssistantStreamError():
                _patchReply(
                  replyId,
                  (m) => m.copyWith(errorCode: event.errorCode),
                );
              case AssistantMessageEnd():
                if (event.errorCode == 'FEATURE_DISABLED') {
                  state = state.copyWith(disabled: true);
                }
                _patchReply(
                  replyId,
                  (m) => m.copyWith(
                    status: event.status,
                    errorCode: event.errorCode ?? m.errorCode,
                  ),
                );
                state = state.copyWith(freeLeftToday: event.freeLeftToday);
                _endReply();
            }
          },
          onError: (Object e, StackTrace st) {
            if (!done.isCompleted) done.completeError(e, st);
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
        );
    return done.future;
  }

  /// Applies [patch] to the reply streaming in; every event but
  /// tool_status also ends the progress line.
  void _patchReply(
    int? replyId,
    AssistantMessage Function(AssistantMessage) patch,
  ) {
    if (replyId == null) return;
    state = state.copyWith(
      clearToolStatus: true,
      messages: [
        for (final m in state.messages) m.id == replyId ? patch(m) : m,
      ],
    );
  }

  void _endReply({Object? sendError}) {
    _reply = null;
    state = state.copyWith(
      replying: false,
      clearToolStatus: true,
      sendError: sendError,
    );
  }

  void _failSend(AssistantMessage local, Object error) {
    _reply = null;
    if (error is AuthExpiredException) {
      debugLog('assistant: send failed, session expired');
    } else {
      debugLog('assistant: send failed (${error.runtimeType})');
    }
    var attachments = local.attachments;
    var errorCode = error is ApiException ? error.errorCode : null;
    Object? sendError = error;
    if (error is ApiException && errorCode == attachmentUnavailableErrorCode) {
      attachments = _withoutGone(attachments, error.params);
      if (attachments.any(_needsUpload) &&
          !attachments.any((a) => a is AssistantDeletedAttachment)) {
        // Only expired uploads: nothing is lost, Retry uploads them again.
        errorCode = null;
        sendError = null;
      } else {
        // The pickers offered it from an outdated list.
        if (ref.exists(garmentsProvider)) {
          unawaited(ref.read(garmentsProvider.notifier).refresh());
        }
        if (ref.exists(outfitsProvider)) {
          unawaited(ref.read(outfitsProvider.notifier).refresh());
        }
      }
    }
    state = state.copyWith(
      replying: false,
      clearToolStatus: true,
      disabled: errorCode == 'FEATURE_DISABLED' ? true : null,
      sendError: sendError,
      messages: [
        for (final m in state.messages)
          m.id == local.id
              ? m.copyWith(
                  status: AssistantMessageStatus.failed,
                  errorCode: errorCode,
                  attachments: attachments,
                )
              : m,
      ],
    );
  }

  /// [attachments] with those the refusal's [params] name marked deleted; a
  /// photo still on this device goes back to not uploaded instead (the
  /// backend keeps an unsent upload for a day).
  static List<AssistantAttachment> _withoutGone(
    List<AssistantAttachment> attachments,
    Map<String, dynamic>? params,
  ) {
    final listed = params?['attachments'];
    final gone = {
      if (listed is List)
        for (final item in listed)
          if (item is Map) (item['type'], item['id']),
    };
    return [
      for (final a in attachments)
        if (!gone.contains((a.toJson()?['type'], a.toJson()?['id'])))
          a
        else if (a case AssistantPhotoAttachment(
          :final path?,
        ) when File(path).existsSync())
          AssistantPhotoAttachment(path)
        else
          const AssistantDeletedAttachment(),
    ];
  }

  /// Re-reads the conversation once the backend has stopped the broken
  /// reply. [unsent], when the backend turns out not to have it, is marked
  /// failed so it can be retried.
  void _resyncSoon(int epoch, {AssistantMessage? unsent}) {
    unawaited(() async {
      await Future<void>.delayed(resyncDelay);
      if (!_isCurrent(epoch)) return;
      await syncConversation();
      if (!_isCurrent(epoch) || unsent == null) return;
      final stillLocal = state.messages.any((m) => m.id == unsent.id);
      if (!stillLocal) return;
      state = state.copyWith(
        messages: [
          for (final m in state.messages)
            m.id == unsent.id
                ? m.copyWith(status: AssistantMessageStatus.failed)
                : m,
        ],
      );
    }());
  }

  /// Runs a proposal the user confirmed. A confirm whose outcome is unknown
  /// keeps its key, so the next tap replays it; a failed run is tried again
  /// with a new key, as the backend expects.
  Future<void> confirmAction(AssistantAction action) async {
    final id = action.id;
    if (!action.status.canConfirm || state.actionsInFlight.contains(id)) {
      return;
    }
    final generation = _generation;
    _startAction(id);
    final key = _confirmKeyFor(id);
    try {
      final device = await readDeviceContext();
      if (!_isLive(generation)) return;
      final outcome = await service().confirmAction(
        id,
        idempotencyKey: key,
        timezone: device.timezone,
      );
      _confirmKeys.remove(id);
      if (!_isLive(generation)) return;
      _applyAction(outcome.action, outcome.cards);
      _refreshAfter(outcome.action);
    } on SessionChangedException {
      return;
    } on ApiException catch (e) {
      if (!_isLive(generation)) return;
      switch (e.errorCode) {
        case 'ASSISTANT_ACTION_IN_PROGRESS':
          _applyStatus(id, AssistantActionStatus.processing);
          _watchAction(id, generation);
        case 'ASSISTANT_ACTION_EXPIRED':
          _confirmKeys.remove(id);
          _applyStatus(id, AssistantActionStatus.expired);
        case 'ASSISTANT_ACTION_ALREADY_HANDLED' || 'ASSISTANT_ACTION_NOT_FOUND':
          _confirmKeys.remove(id);
          unawaited(syncConversation());
        case _
            when isKeyedAnswer(
              statusCode: e.statusCode,
              errorCode: e.errorCode,
            ):
          // Refused before running (paused, no points…) or failed while
          // running: the re-read shows which.
          _confirmKeys.remove(id);
          _setActionError(id, e);
          unawaited(syncConversation());
        default:
          _failUnknown(id, e, generation);
      }
    } catch (e) {
      if (!_isLive(generation)) return;
      _failUnknown(id, e, generation);
    } finally {
      if (_isLive(generation)) _endAction(id);
    }
  }

  /// Cancels a proposal; cancelling one already cancelled succeeds.
  Future<void> cancelAction(AssistantAction action) async {
    final id = action.id;
    if (!action.status.canCancel || state.actionsInFlight.contains(id)) {
      return;
    }
    final generation = _generation;
    _startAction(id);
    try {
      final outcome = await service().cancelAction(id);
      if (!_isLive(generation)) return;
      _confirmKeys.remove(id);
      _applyAction(outcome.action, outcome.cards);
    } on SessionChangedException {
      return;
    } on ApiException catch (e) {
      if (!_isLive(generation)) return;
      if (e.errorCode == 'ASSISTANT_ACTION_ALREADY_HANDLED' ||
          e.errorCode == 'ASSISTANT_ACTION_NOT_FOUND') {
        unawaited(syncConversation());
      } else {
        _setActionError(id, e);
      }
    } catch (e) {
      if (!_isLive(generation)) return;
      debugLog('assistant: cancel failed (${e.runtimeType})');
      _setActionError(id, e);
    } finally {
      if (_isLive(generation)) _endAction(id);
    }
  }

  bool _isLive(int generation) => generation == _generation && ref.mounted;

  String _confirmKeyFor(int id) {
    final kept = _confirmKeys[id];
    if (kept != null && now().difference(kept.madeAt) < keptKeyMaxAge) {
      return kept.key;
    }
    final key = newIdempotencyKey();
    _confirmKeys[id] = (key: key, madeAt: now());
    return key;
  }

  void _startAction(int id) {
    state = state.copyWith(
      actionsInFlight: {...state.actionsInFlight, id},
      actionErrors: {...state.actionErrors}..remove(id),
    );
  }

  void _endAction(int id) {
    state = state.copyWith(
      actionsInFlight: {...state.actionsInFlight}..remove(id),
    );
  }

  void _setActionError(int id, Object error) {
    if (error is AuthExpiredException) {
      debugLog('assistant: action $id failed, session expired');
    } else {
      debugLog('assistant: action $id failed (${error.runtimeType})');
    }
    state = state.copyWith(actionErrors: {...state.actionErrors, id: error});
  }

  /// No answer (timeout, dropped connection, bare 5xx): the run may have
  /// started. The key stays, and the conversation shows how it went.
  void _failUnknown(int id, Object error, int generation) {
    _setActionError(id, error);
    _watchAction(id, generation);
  }

  /// The action's card wherever it is in the conversation.
  AssistantPendingActionCard? _actionCard(int id) {
    for (final m in state.messages) {
      for (final card in m.cards) {
        if (card is AssistantPendingActionCard && card.action.id == id) {
          return card;
        }
      }
    }
    return null;
  }

  /// Puts [action] in its card; [resultCards], when there are any, replace
  /// the card's results.
  void _applyAction(AssistantAction action, List<AssistantCard> resultCards) {
    if (_actionCard(action.id) == null) return;
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          m.cards.any(
                (c) =>
                    c is AssistantPendingActionCard && c.action.id == action.id,
              )
              ? m.copyWith(
                  cards: [
                    for (final c in m.cards)
                      c is AssistantPendingActionCard &&
                              c.action.id == action.id
                          ? AssistantPendingActionCard(
                              action: action,
                              resultCards: resultCards.isEmpty
                                  ? c.resultCards
                                  : resultCards,
                            )
                          : c,
                  ],
                )
              : m,
      ],
    );
  }

  void _applyStatus(int id, AssistantActionStatus status) {
    final card = _actionCard(id);
    if (card == null) return;
    _applyAction(card.action.copyWith(status: status), const []);
  }

  /// Re-reads the conversation until the action stops running. A run that
  /// turns out to have succeeded refreshes what it changed; one that failed
  /// ends its key (a new attempt gets a new one); one that never started
  /// keeps it.
  void _watchAction(int id, int generation) {
    if (!_watchedActions.add(id)) return;
    unawaited(() async {
      try {
        for (var i = 0; i < actionPollLimit; i++) {
          await Future<void>.delayed(i == 0 ? resyncDelay : actionPollInterval);
          if (!_isLive(generation)) return;
          await syncConversation();
          if (!_isLive(generation)) return;
          final action = _actionCard(id)?.action;
          if (action == null) return;
          switch (action.status) {
            case AssistantActionStatus.processing:
              continue;
            case AssistantActionStatus.succeeded:
              _confirmKeys.remove(id);
              state = state.copyWith(
                actionErrors: {...state.actionErrors}..remove(id),
              );
              _refreshAfter(action);
            case AssistantActionStatus.failed ||
                AssistantActionStatus.cancelled ||
                AssistantActionStatus.expired:
              _confirmKeys.remove(id);
            case _:
              break;
          }
          return;
        }
      } finally {
        if (generation == _generation) _watchedActions.remove(id);
      }
    }());
  }

  Future<AssistantGarmentDraftDetail> readGarmentDraft(int draftId) =>
      service().getGarmentDraft(draftId);

  /// Updates [draft] wherever the conversation shows it.
  void applyGarmentDraft(AssistantGarmentDraft draft) {
    List<AssistantCard> patch(List<AssistantCard> cards) => [
      for (final c in cards)
        switch (c) {
          AssistantGarmentDraftCard() when c.draft.id == draft.id =>
            AssistantGarmentDraftCard(draft),
          AssistantPendingActionCard() => AssistantPendingActionCard(
            action: c.action,
            resultCards: patch(c.resultCards),
          ),
          _ => c,
        },
    ];
    state = state.copyWith(
      messages: [
        for (final m in state.messages)
          m.cards.isEmpty ? m : m.copyWith(cards: patch(m.cards)),
      ],
    );
  }

  /// Refreshes what a succeeded action changed. Points refresh on their own
  /// ([AssistantService.confirmAction]).
  void _refreshAfter(AssistantAction action) {
    final result = action.result ?? const <String, dynamic>{};
    switch (action.kind) {
      case AssistantActionKind.tryOn:
        if (ref.exists(outfitsProvider)) {
          unawaited(ref.read(outfitsProvider.notifier).refresh());
        }
      case AssistantActionKind.dailyGenerate ||
          AssistantActionKind.pinDailyOutfit:
        final date = DateTime.tryParse('${result['date']}');
        if (date == null) return;
        if (action.kind == AssistantActionKind.pinDailyOutfit) {
          // Outfit Details' Planned dates live in the outfits and their cache.
          OutfitService().clearGroupCache();
          if ((result['outfit_id'] as num?)?.toInt() case final outfitId?) {
            OutfitPinsNotifier.announcePinnedElsewhere(date, outfitId);
          }
          ref.invalidate(outfitPinsProvider(pinMonthOf(date)));
          if (ref.exists(outfitsProvider)) {
            unawaited(ref.read(outfitsProvider.notifier).refresh());
          }
        }
        final today = now();
        final isToday =
            date.year == today.year &&
            date.month == today.month &&
            date.day == today.day;
        if (isToday && ref.exists(dailyOutfitProvider)) {
          unawaited(ref.read(dailyOutfitProvider.notifier).refresh());
        }
      case AssistantActionKind.addSavedOutfitToTrip ||
          AssistantActionKind.addToSuitcase:
        final tripId = (result['trip_id'] as num?)?.toInt();
        if (tripId == null || !ref.exists(tripDetailProvider(tripId))) return;
        unawaited(
          ref
              .read(tripDetailProvider(tripId).notifier)
              .reloadTripDetail()
              .catchError((Object e) {
                debugLog('assistant: trip reload failed (${e.runtimeType})');
              }),
        );
      case AssistantActionKind.updateGarment:
        final garmentId = (result['garment_id'] as num?)?.toInt();
        if (garmentId == null) return;
        final name = result['name'];
        final isOwned = result['is_owned'];
        final isHidden = result['is_hidden'];
        GarmentService().announceGarmentChangedElsewhere((
          garmentId: garmentId,
          name: name is String ? name : null,
          isOwned: isOwned is bool ? isOwned : null,
          isHidden: isHidden is bool ? isHidden : null,
        ));
        if (ref.exists(garmentsProvider)) {
          unawaited(ref.read(garmentsProvider.notifier).refresh());
        }
      // An analysed photo changes nothing until the user adds it.
      case AssistantActionKind.outfitAdvice ||
          AssistantActionKind.analyzeGarmentPhoto ||
          null:
        break;
    }
  }

  /// Clears an action's failure once the page has dealt with it.
  void clearActionError(int id) {
    if (!state.actionErrors.containsKey(id)) return;
    state = state.copyWith(actionErrors: {...state.actionErrors}..remove(id));
  }

  /// Clears [AssistantChatState.sendError] once the page has shown it.
  void clearSendError() {
    if (state.sendError != null) state = state.copyWith(clearSendError: true);
  }
}

/// Never asks for location permission: the assistant only uses a position
/// the app may already read (the weather's), else the backend uses the
/// profile's place.
Future<AssistantDeviceContext> _readDeviceContext() async {
  String? timezone;
  try {
    timezone = (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {}
  double? latitude;
  double? longitude;
  try {
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      final last = await Geolocator.getLastKnownPosition();
      latitude = last?.latitude;
      longitude = last?.longitude;
    }
  } catch (_) {}
  return (timezone: timezone, latitude: latitude, longitude: longitude);
}
