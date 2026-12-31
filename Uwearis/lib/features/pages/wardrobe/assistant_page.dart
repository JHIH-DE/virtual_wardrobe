import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart' show Geolocator;
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/wardrobe_shell.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers/agent_status_provider.dart';
import '../../../core/providers/assistant_chat_provider.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/locale_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../core/utils/route_observer.dart';
import '../../../core/utils/voice_dictation.dart';
import '../../../data/assistant.dart';
import '../../../data/garment.dart';
import '../../../data/outfit.dart';
import '../../../data/points.dart';
import '../../../l10n/assistant_error_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/agent/agent_avatar.dart';
import '../../widgets/agent/assistant_attachment_sheet.dart';
import '../../widgets/agent/assistant_attachment_strip.dart';
import '../../widgets/agent/assistant_card_list.dart';
import '../../widgets/agent/assistant_input_bar.dart';
import '../../widgets/agent/assistant_message_bubble.dart';
import '../../widgets/common/buttons/action_disc_button.dart';
import '../../widgets/common/buttons/pill_button.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/images/app_image.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/images/fullscreen_image_viewer.dart';
import '../../widgets/common/adaptive_side_layout.dart';
import '../../widgets/common/app_svg_icon.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/nav_bar_tab.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/photo_source_dialog.dart';
import '../../widgets/common/section_title.dart';
import '../../widgets/common/wardrobe_nav_bar.dart';
import '../../widgets/garment/garment_upload_helper.dart';
import '../../widgets/outfit/outfit_title.dart';
import '../settings/my_outfit_profile_page.dart';
import 'assistant_garment_picker_page.dart';
import 'assistant_history_page.dart';
import 'assistant_navigation.dart';
import 'assistant_outfit_picker_page.dart';
import 'outfit_insights_page.dart';
import 'outfit_schedule_sheet.dart';
import 'trips_page.dart';
import 'wardrobe_insights_page.dart';

/// The assistant, opened from the nav bar's center button. Without a
/// conversation it shows shortcuts into the app's main flows and its
/// insights pages; once there are messages, the conversation
/// ([assistantChatProvider]). The chat parts show only while
/// [AppConfig.enableAssistantChat] is on.
class AssistantPage extends ConsumerStatefulWidget {
  /// Switches the shell's tab, for a card that opens one; null hides those.
  final ValueChanged<WardrobeTab>? onSelectTab;

  /// Attached to the message from the start (Ask Uwearis).
  final AssistantAttachment? initialAttachment;

  const AssistantPage({super.key, this.onSelectTab, this.initialAttachment});

  /// Whether a garment or outfit elsewhere in the app offers Ask Uwearis.
  static bool get canAsk =>
      AppConfig.enableAssistantChat && AppConfig.enableAssistantAttachments;

  /// Opens the assistant over [context]'s page with [attachment] in the
  /// message being written. Nothing is sent. Ignored once that page is
  /// covered, so a double tap opens one.
  static void ask(BuildContext context, AssistantAttachment attachment) {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AssistantPage(initialAttachment: attachment),
      ),
    );
  }

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage>
    with WidgetsBindingObserver, RouteAware {
  static const double _avatarSize = 58;
  static const _maxAttachments = AssistantChatNotifier.maxAttachments;
  static const _suggestionsDebounce = Duration(milliseconds: 300);
  static const _suggestionsTapGuardTime = Duration(milliseconds: 400);
  static const _photoKindDelay = Duration(milliseconds: 1500);
  static const _photoUploadWait = Duration(seconds: 4);

  // Ask Uwearis can open a second assistant over a page the first one led
  // to; only the last to close leaves the assistant off screen.
  static int _openPages = 0;

  final _inputController = TextEditingController();
  late final _voice = VoiceDictation(
    controller: _inputController,
    maxLength: AssistantChatNotifier.maxMessageLength,
    onProblem: _showVoiceProblem,
  );

  // Attached to the message being written.
  late List<AssistantAttachment> _attachments = [?widget.initialAttachment];

  // Questions about [_attachments], or without any to open a conversation.
  List<AssistantSuggestion> _suggestions = const [];

  // [_suggestions] are about earlier attachments; new ones are on the way.
  bool _suggestionsOutdated = false;

  // The day [_suggestions] were asked for: they name today's temperatures.
  DateTime? _suggestionsDay;

  // Bumped by every request and change of attachments or conversation, so
  // only the latest reply is shown.
  int _suggestionsRequest = 0;
  Timer? _suggestionsDelay;

  // [_suggestionsDelay] is holding the questions back for photos to upload.
  bool _awaitingUpload = false;

  // The attachments [_suggestions] were last asked for; [_uploadPhotos] swaps
  // in uploaded ones, which can get better questions.
  List<AssistantAttachment>? _suggestionsFor;
  bool _loadingSuggestions = false;

  // Asks once more while the backend is still looking at a photo.
  Timer? _photoKindTimer;

  // Uploads the attached photos one after another.
  bool _uploadingPhotos = false;

  // Not tried again until their message is sent: every try counts towards the
  // backend's hourly limit.
  final Set<AssistantAttachment> _failedUploads = {};

  // AI consent was declined: photos wait until their message is sent.
  bool _uploadOnSend = false;

  // Suggestions push the shortcuts down, or cover a message, as they appear:
  // a tap right after that was meant for what was there before.
  Timer? _suggestionsTapGuard;

  // A question was just put in the field and its row is gone: a double tap's
  // second tap must not reach the message behind it.
  bool _justFilledIn = false;
  Timer? _justFilledInTimer;

  // One menu, camera, album or picker at a time.
  bool _addingAttachment = false;

  // One card's navigation at a time: a double tap opens one page.
  bool _navigating = false;

  // Covers a confirm's consent and virtual-model checks; the notifier
  // guards the request itself.
  bool _confirmingAction = false;

  // Covers a send's consent check; the notifier guards the send itself.
  bool _sending = false;

  // Read in initState: the page tells it when it leaves, after `ref` is gone.
  late final AgentStatusNotifier _agentStatus;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  bool get _chatEnabled => AppConfig.enableAssistantChat;

  @override
  void initState() {
    super.initState();
    _agentStatus = ref.read(agentStatusProvider.notifier);
    if (!_chatEnabled) return;
    _openPages++;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _agentStatus.setAssistantVisible(true);
      ref.read(assistantChatProvider.notifier)
        ..clearPause()
        ..ensureLoaded();
      // One already open and blank; else the listener in build asks.
      _loadSuggestions();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_chatEnabled && route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    _suggestionsDelay?.cancel();
    _suggestionsTapGuard?.cancel();
    _photoKindTimer?.cancel();
    _justFilledInTimer?.cancel();
    if (_chatEnabled) {
      routeObserver.unsubscribe(this);
      WidgetsBinding.instance.removeObserver(this);
      if (--_openPages == 0) _agentStatus.setAssistantVisible(false);
    }
    _voice.dispose();
    _inputController.dispose();
    super.dispose();
  }

  // A page opened from a card covers the assistant: a reply or action that
  // ends meanwhile is news again.
  @override
  void didPushNext() {
    _voice.cancel();
    _agentStatus.setAssistantVisible(false);
  }

  @override
  void didPopNext() {
    _agentStatus.setAssistantVisible(true);
    _reloadSuggestionsOnNewDay();
  }

  /// A reply cut off while the app was in the background is stored by then.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _voice.cancel();
    if (state == AppLifecycleState.resumed) {
      ref.read(assistantChatProvider.notifier)
        ..clearPause()
        ..syncConversation();
      _reloadSuggestionsOnNewDay();
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(agentStatusProvider);
    final chat = _chatEnabled
        ? ref.watch(assistantChatProvider)
        : const AssistantChatState(loaded: true);
    if (_chatEnabled) {
      ref.listen(assistantChatProvider, (previous, next) {
        if (next.isBlank != (previous?.isBlank ?? false) ||
            _wantsSuggestions(next) !=
                (previous != null && _wantsSuggestions(previous))) {
          _loadSuggestions();
        }
        final error = next.sendError ?? next.loadError;
        final before = previous?.sendError ?? previous?.loadError;
        final actionExpired = next.actionErrors.values.any(
          (e) =>
              e is AuthExpiredException &&
              !(previous?.actionErrors.values.contains(e) ?? false),
        );
        if ((error is AuthExpiredException && !identical(error, before)) ||
            actionExpired) {
          AuthExpiredHandler.handle(context);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(
        title: _l10n.assistantTitle,
        actions: _chatEnabled ? _buildToolbarActions(chat) : null,
      ),
      // A Scaffold of its own, so the page scrolls behind the input bar and the
      // bar still rises with the keyboard: a bottomNavigationBar doesn't.
      body: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        bottomNavigationBar: _chatEnabled ? _buildBottomBar(chat) : null,
        body: Builder(
          builder: (bodyContext) => _buildBody(
            status,
            chat,
            bottomInset: MediaQuery.paddingOf(bodyContext).bottom,
          ),
        ),
      ),
    );
  }

  /// In a conversation, questions about what is attached, to put in the empty
  /// field. A blank one lists its questions in the page instead. Their row
  /// keeps its height all the while something is attached, so the messages
  /// (and an action's Confirm) don't move under a finger as they come and go;
  /// it gives way where the bar needs the room.
  Widget _buildAttachmentQuestions(AssistantChatState chat) {
    return ValueListenableBuilder(
      valueListenable: _inputController,
      builder: (context, value, _) {
        final showing = _suggestions.isNotEmpty && value.text.trim().isEmpty;
        return Stack(
          children: [
            // Only for its height.
            const Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: PillButton(icon: LucideIcons400.shirt, label: ''),
            ),
            if (showing)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    for (final (i, suggestion) in _suggestions.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      PillButton(
                        icon: _suggestionIcon(suggestion.kind),
                        label: suggestion.text,
                        enabled: !_suggestionsOutdated,
                        onPressed: () => _fillIn(suggestion),
                      ),
                    ],
                  ],
                ),
              )
            else if (_justFilledIn)
              const Positioned.fill(
                child: AbsorbPointer(child: SizedBox.expand()),
              ),
          ],
        );
      },
    );
  }

  Widget _buildBottomBar(AssistantChatState chat) {
    final wanted = !chat.isEmpty && !chat.disabled && _attachments.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final questions = math.max(
          AppDimens.minTouchTarget,
          scaler.scale(PillButton.pillHeight),
        );
        final fits =
            wanted &&
            constraints.maxHeight >=
                questions + AssistantInputBar.heightWithAttachments(context);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fits) _buildAttachmentQuestions(chat),
            // Keyed, so the field keeps its focus as the row comes and goes.
            Flexible(key: const ValueKey('bar'), child: _buildInputBar(chat)),
          ],
        );
      },
    );
  }

  Widget _buildInputBar(AssistantChatState chat) {
    return ListenableBuilder(
      listenable: _voice,
      builder: (context, _) => AssistantInputBar(
        controller: _inputController,
        maxLength: AssistantChatNotifier.maxMessageLength,
        replying: chat.replying,
        enabled: !chat.disabled,
        caption: chat.disabled ? _l10n.assistantPaused : null,
        price: _messagePrice(chat),
        attachments: _attachments,
        onAddAttachment: AppConfig.enableAssistantAttachments
            ? _addAttachment
            : null,
        onRemoveAttachment: (attachment) => _setAttachments([
          for (final a in _attachments)
            if (!identical(a, attachment)) a,
        ]),
        onSend: _sendMessage,
        onStop: () => ref.read(assistantChatProvider.notifier).stopReply(),
        listening: _voice.active,
        onVoice: AppConfig.enableAssistantVoice
            ? () => _voice.toggle(Localizations.localeOf(context))
            : null,
      ),
    );
  }

  /// New Chat once there are messages, History on a blank conversation. One
  /// that failed to open offers both ways out of it.
  List<Widget> _buildToolbarActions(AssistantChatState chat) {
    // Which one isn't known until the last conversation has been read.
    if (chat.isEmpty &&
        (chat.loading || (!chat.loaded && chat.loadError == null))) {
      return const [];
    }
    final failedToOpen =
        chat.isEmpty && chat.loadError != null && chat.conversationId != null;
    return [
      if (chat.isEmpty)
        ActionDiscButton(
          icon: const Icon(
            Icons.history,
            size: ActionDisc.iconSize,
            color: AppColors.icon,
          ),
          tooltip: _l10n.assistantHistory,
          onPressed: () => AssistantHistoryPage.open(context),
        ),
      if (!chat.isEmpty || failedToOpen)
        ActionDiscButton(
          icon: const Icon(
            Icons.add_comment_outlined,
            size: ActionDisc.iconSize,
            color: AppColors.icon,
          ),
          tooltip: _l10n.assistantMenuNewChat,
          onPressed: () =>
              ref.read(assistantChatProvider.notifier).startNewConversation(),
        ),
    ];
  }

  /// [bottomInset]: what the input bar and the system cover.
  Widget _buildBody(
    AgentStatus status,
    AssistantChatState chat, {
    required double bottomInset,
  }) {
    if (chat.loading && chat.isEmpty) {
      return const Center(child: AppSpinner());
    }
    if (chat.isEmpty) return _buildStart(status, chat, bottomInset);
    return _buildConversation(chat, bottomInset);
  }

  Widget _buildStart(
    AgentStatus status,
    AssistantChatState chat,
    double bottomInset,
  ) {
    // Outfit Insights has nothing to analyse without an outfit.
    final hasOutfits = ref.watch(outfitsProvider).value?.isNotEmpty ?? false;
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottomInset),
      children: [
        if (chat.loadError != null &&
            chat.loadError is! AuthExpiredException) ...[
          _buildLoadFailure(chat),
          const SizedBox(height: AppDimens.titleGap),
        ],
        _buildGreeting(status),
        const SizedBox(height: AppDimens.titleGap),
        if (_suggestions.isNotEmpty && !chat.disabled) ...[
          _buildSuggestions(),
          const SizedBox(height: AppDimens.titleGap),
        ],
        _buildShortcutGrid(_shortcuts()),
        const SizedBox(height: AppDimens.titleGap),
        _buildInsightsSection(_insights(hasOutfits: hasOutfits)),
      ],
    );
  }

  Widget _buildLoadFailure(AssistantChatState chat) {
    final notifier = ref.read(assistantChatProvider.notifier);
    final conversationId = chat.conversationId;
    return AppListCard(
      leading: const Icon(
        LucideIcons400.circleAlert,
        size: AppListCard.leadingIconSize,
        color: AppColors.error,
      ),
      trailing: TextActionButton(
        TextAction(
          icon: LucideIcons400.rotateCw,
          label: _l10n.retry,
          onPressed: () => conversationId == null
              ? notifier.reload()
              : notifier.openConversation(conversationId),
        ),
      ),
      child: Text(
        _l10n.assistantHistoryLoadFailed,
        style: AppTextStyle.medium14,
      ),
    );
  }

  Widget _buildConversation(AssistantChatState chat, double bottomInset) {
    final messages = chat.messages;
    final canAttach = AppConfig.enableAssistantAttachments && !chat.disabled;
    final last = messages.last;
    final activeReplyId =
        chat.replying &&
            last.role == AssistantRole.model &&
            last.status == AssistantMessageStatus.streaming
        ? last.id
        : null;
    // Sent, but the reply hasn't started: its progress shows on its own.
    final awaitingReply = chat.replying && last.role == AssistantRole.user;
    final count = messages.length + (awaitingReply ? 1 : 0);
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 300) {
          ref.read(assistantChatProvider.notifier).loadOlderMessages();
        }
        return false;
      },
      child: ListView.builder(
        reverse: true,
        padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
        itemCount: count + (chat.hasOlder ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == count) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: AppSpinner(size: 24, strokeWidth: 3)),
            );
          }
          final AssistantMessage message;
          final bool active;
          if (awaitingReply && index == 0) {
            message = const AssistantMessage(
              id: 0,
              role: AssistantRole.model,
              text: '',
              status: AssistantMessageStatus.streaming,
            );
            active = true;
          } else {
            message = messages[count - 1 - index];
            active = message.id == activeReplyId;
          }
          return Padding(
            padding: const EdgeInsets.only(top: AppDimens.cardSpacing),
            child: AssistantMessageBubble(
              key: ValueKey(message.id),
              message: message,
              isActiveReply: active,
              toolStatus: active ? chat.toolStatus : null,
              errorText: _errorTextFor(message, chat),
              onRetry: _retryFor(message, chat),
              onEdit: _editFor(message, chat),
              attachments: message.attachments.isNotEmpty
                  ? _buildSentAttachments(message.attachments)
                  : null,
              cardsBuilder: (cards) => AssistantCardList(
                cards: cards,
                canNavigate: (card) => canOpenAssistantScreen(
                  card,
                  canSelectTab: widget.onSelectTab != null,
                ),
                onNavigate: (card) => _navigate(
                  () => openAssistantScreen(
                    context,
                    ref,
                    card,
                    onSelectTab: widget.onSelectTab,
                    onAskAssistant: _attach,
                  ),
                ),
                onGarmentTap: (id) => _navigate(() => _openGarment(id)),
                onOutfitTap: (outfit) => _navigate(
                  () => openAssistantOutfitCard(
                    context,
                    ref,
                    outfit,
                    onAskAssistant: _attach,
                  ),
                ),
                onGarmentLongPress: canAttach ? _showGarmentCardMenu : null,
                onOutfitLongPress: canAttach ? _showOutfitCardMenu : null,
                isActionBusy: (action) =>
                    chat.actionsInFlight.contains(action.id),
                actionErrorText: (action) => _actionErrorText(action, chat),
                onConfirmAction: _confirmAction,
                onCancelAction: (action) => ref
                    .read(assistantChatProvider.notifier)
                    .cancelAction(action),
                onReviewDraft: (draft) => _navigate(
                  () => openAssistantGarmentDraft(
                    context,
                    ref,
                    draft,
                    onChanged: ref
                        .read(assistantChatProvider.notifier)
                        .applyGarmentDraft,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSentAttachments(List<AssistantAttachment> attachments) {
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final attachment in attachments)
          AssistantAttachmentThumbnail(
            attachment: attachment,
            onTap: switch (attachment) {
              AssistantGarmentAttachment(:final garment) => () => _navigate(
                () => _openGarment(garment.id),
              ),
              AssistantOutfitAttachment(:final outfit) => () => _navigate(
                () => openAssistantOutfit(
                  context,
                  ref,
                  outfitId: outfit.id,
                  groupId: outfit.groupId,
                  onAskAssistant: _attach,
                ),
              ),
              AssistantPhotoAttachment() => () => _navigate(
                () => _viewPhoto(attachment),
              ),
              AssistantDeletedAttachment() => null,
            },
          ),
      ],
    );
  }

  String? _errorTextFor(AssistantMessage message, AssistantChatState chat) {
    if (message.status != AssistantMessageStatus.failed) return null;
    // The pause itself is explained above the field.
    if (message.role == AssistantRole.user &&
        message.errorCode == featureDisabledErrorCode) {
      return _l10n.assistantNotSent;
    }
    final sendError = chat.sendError;
    if (message.role == AssistantRole.user &&
        message.id < 0 &&
        sendError != null &&
        identical(message, chat.messages.last)) {
      return assistantErrorMessage(_l10n, sendError);
    }
    return assistantErrorCodeMessage(_l10n, message.errorCode) ??
        (message.role == AssistantRole.model
            ? _l10n.assistantReplyFailed
            : _l10n.assistantSendFailed);
  }

  /// No Retry while it can't succeed: a reply in flight, the assistant
  /// paused, not enough points, or something attached is gone.
  VoidCallback? _retryFor(AssistantMessage message, AssistantChatState chat) {
    if (message.status != AssistantMessageStatus.failed) return null;
    if (chat.replying || chat.disabled) return null;
    if (message.errorCode == insufficientPointsErrorCode ||
        _lostAttachment(message)) {
      return null;
    }
    return () => _withAiConsent(
      () => ref.read(assistantChatProvider.notifier).retryMessage(message),
    );
  }

  bool _lostAttachment(AssistantMessage message) =>
      message.errorCode == attachmentUnavailableErrorCode ||
      message.errorCode == photoInvalidErrorCode ||
      !ref.read(assistantChatProvider.notifier).canResendAttachments(message);

  /// In place of Retry once something attached is gone or can't be used: the
  /// text and what is left go back in the field.
  VoidCallback? _editFor(AssistantMessage message, AssistantChatState chat) {
    if (message.status != AssistantMessageStatus.failed || chat.replying) {
      return null;
    }
    return _lostAttachment(message) ? () => _editMessage(message) : null;
  }

  void _editMessage(AssistantMessage message) {
    if (_inputController.text.trim().isNotEmpty || _attachments.isNotEmpty) {
      showAppSnackBar(context, _l10n.assistantFinishDraftFirst);
      return;
    }
    final question = ref
        .read(assistantChatProvider.notifier)
        .takeForEditing(message);
    if (question == null) return;
    _inputController.text = question.text;
    _failedUploads.addAll(question.attachments);
    _setAttachments([
      for (final a in question.attachments)
        if (a is! AssistantDeletedAttachment) a,
    ]);
  }

  /// The last confirm / cancel failure, else a failed run's stored error.
  String? _actionErrorText(AssistantAction action, AssistantChatState chat) {
    final error = chat.actionErrors[action.id];
    if (error != null) {
      return assistantErrorMessage(
        _l10n,
        error,
        fallback: _l10n.assistantActionFailed,
      );
    }
    if (action.status != AssistantActionStatus.failed) return null;
    return assistantErrorCodeMessage(_l10n, action.errorCode) ??
        _l10n.assistantActionFailed;
  }

  /// A try-on, styling advice or a photo's analysis sends photos and
  /// garments to the AI, and a try-on needs the virtual model, as everywhere else in the app.
  Future<void> _confirmAction(AssistantAction action) async {
    if (_confirmingAction) return;
    _confirmingAction = true;
    try {
      final kind = action.kind;
      if (kind == AssistantActionKind.tryOn ||
          kind == AssistantActionKind.outfitAdvice ||
          kind == AssistantActionKind.analyzeGarmentPhoto) {
        if (!await ensureAiConsent(context) || !mounted) return;
      }
      if (kind == AssistantActionKind.tryOn) {
        if (!await ensureVirtualModelReady(context, ref) || !mounted) return;
      }
      unawaited(ref.read(assistantChatProvider.notifier).confirmAction(action));
    } finally {
      _confirmingAction = false;
    }
  }

  /// Free while today's free messages last, then the points a message costs.
  AssistantMessagePrice? _messagePrice(AssistantChatState chat) {
    if (chat.disabled) return null;
    final points = ref.watch(pointsProvider).value;
    final freeLeft =
        chat.freeLeftToday ??
        points?.freeLeftTodayOf(PointsAction.assistantMessage);
    if (freeLeft == null) return null;
    if (freeLeft > 0) {
      return (
        label: _l10n.pointsCostFree,
        description: _l10n.assistantFreeMessagesLeft(freeLeft),
        free: true,
      );
    }
    final cost = points?.costOf(PointsAction.assistantMessage);
    if (cost == null || cost == 0) return null;
    return (
      label: _l10n.assistantMessageCostShort(cost),
      description: _l10n.assistantMessageCost(cost),
      free: false,
    );
  }

  Widget _buildGreeting(AgentStatus status) {
    return Column(
      children: [
        AgentAvatar(size: _avatarSize, status: status),
        const SizedBox(height: AppDimens.cardSpacing),
        Text(
          _l10n.assistantGreeting,
          textAlign: TextAlign.center,
          style: AppTextStyle.bold24,
        ),
      ],
    );
  }

  Widget _buildSuggestions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, suggestion) in _suggestions.indexed) ...[
          if (i > 0) const SizedBox(height: AppDimens.cardSpacing),
          AppListCard(
            enabled: !_suggestionsOutdated,
            onTap: () => _sendSuggestion(suggestion),
            leading: Icon(
              _suggestionIcon(suggestion.kind),
              size: AppListCard.leadingIconSize,
              color: AppColors.icon,
            ),
            child: Text(suggestion.text, style: AppTextStyle.medium16),
          ),
        ],
      ],
    );
  }

  static IconData _suggestionIcon(AssistantSuggestionKind? kind) =>
      switch (kind) {
        AssistantSuggestionKind.todayOutfit ||
        AssistantSuggestionKind.outfitToday => LucideIcons400.cloudSun,
        AssistantSuggestionKind.tripPacking => LucideIcons400.luggage,
        AssistantSuggestionKind.garmentTemperature =>
          LucideIcons400.thermometer,
        AssistantSuggestionKind.closetGaps ||
        AssistantSuggestionKind.garmentOutfits => LucideIcons400.search,
        AssistantSuggestionKind.reviewOutfit ||
        AssistantSuggestionKind.pickOutfit ||
        AssistantSuggestionKind.compareOutfits ||
        AssistantSuggestionKind.photoReview ||
        AssistantSuggestionKind.photoCompare => LucideIcons400.star,
        AssistantSuggestionKind.photoLook => LucideIcons400.image,
        AssistantSuggestionKind.photoSize => LucideIcons400.ruler,
        AssistantSuggestionKind.photoAdd => LucideIcons400.imagePlus,
        AssistantSuggestionKind.newOutfit ||
        AssistantSuggestionKind.styleGarment ||
        AssistantSuggestionKind.combineGarments ||
        AssistantSuggestionKind.styleGarments ||
        AssistantSuggestionKind.improveOutfit ||
        AssistantSuggestionKind.photoPair ||
        AssistantSuggestionKind.photoCombine ||
        AssistantSuggestionKind.photoRecreate ||
        AssistantSuggestionKind.styleMixed => LucideIcons400.shirt,
        null => LucideIcons400.messageCircle,
      };

  List<_Shortcut> _shortcuts() => [
    _Shortcut(
      // The glyph fills only ~2/3 of its box, so it's drawn larger to
      // match the Lucide glyphs beside it, in the same 24 slot.
      icon: SizedBox.square(
        dimension: AppDimens.iconMediumSize,
        child: OverflowBox(
          maxWidth: 30,
          maxHeight: 30,
          child: AppSvgIcon(NavBarIcon.closet.inactiveAsset, size: 30),
        ),
      ),
      label: _l10n.assistantAddGarment,
      onTap: _addGarment,
    ),
    _Shortcut(
      icon: const Icon(LucideIcons400.shirt),
      label: _l10n.assistantStyleOutfit,
      onTap: () => openAddOutfit(context, ref),
    ),
    _Shortcut(
      icon: const Icon(LucideIcons400.luggage),
      label: _l10n.assistantPrepareTrip,
      onTap: () => handleCreateTrip(context, ref),
    ),
    _Shortcut(
      icon: const Icon(LucideIcons400.calendarDays),
      label: _l10n.assistantScheduleOutfit,
      onTap: () => showOutfitScheduleSheet(context),
    ),
  ];

  List<_Shortcut> _insights({required bool hasOutfits}) => [
    _Shortcut(
      icon: const Icon(
        LucideIcons400.chartColumn,
        size: AppListCard.leadingIconSize,
        color: AppColors.icon,
      ),
      label: _l10n.wardrobeInsights,
      onTap: () => WardrobeInsightsPage.open(context),
    ),
    if (hasOutfits)
      _Shortcut(
        icon: const Icon(
          LucideIcons400.chartPie,
          size: AppListCard.leadingIconSize,
          color: AppColors.icon,
        ),
        label: _l10n.outfitInsights,
        onTap: _openOutfitInsights,
      ),
  ];

  /// Two to a row, or one once a label's longest word no longer fits a
  /// half-width card. Every card's label slot is as tall as the longest
  /// label needs at this width and text size, so all cards share one height.
  Widget _buildShortcutGrid(List<_Shortcut> shortcuts) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final halfLabelWidth =
            (constraints.maxWidth - AppDimens.cardSpacing) / 2 -
            _ShortcutCard.padding.horizontal;
        final perRow =
            shortcuts.every(
              (s) =>
                  longestLatinWordWidth(
                    s.label,
                    _ShortcutCard.labelStyle,
                    scaler,
                  ) <=
                  halfLabelWidth,
            )
            ? 2
            : 1;
        final labelWidth = perRow == 2
            ? halfLabelWidth
            : constraints.maxWidth - _ShortcutCard.padding.horizontal;
        final labelHeight = shortcuts
            .map((s) => _labelHeight(context, s.label, labelWidth))
            .fold(0.0, math.max);
        return Column(
          children: [
            for (var row = 0; row < shortcuts.length; row += perRow) ...[
              if (row > 0) const SizedBox(height: AppDimens.cardSpacing),
              Row(
                children: [
                  for (var i = row; i < row + perRow; i++) ...[
                    if (i > row) const SizedBox(width: AppDimens.cardSpacing),
                    Expanded(
                      child: i < shortcuts.length
                          ? _ShortcutCard(
                              shortcuts[i],
                              labelHeight: labelHeight,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  double _labelHeight(BuildContext context, String label, double width) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: _ShortcutCard.labelStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(width, 0));
    final height = painter.height;
    painter.dispose();
    return height;
  }

  /// The same row card as Settings ([AppListCard]), one per insight.
  Widget _buildInsightsSection(List<_Shortcut> insights) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(_l10n.assistantInsights),
        for (final insight in insights) ...[
          const SizedBox(height: AppDimens.cardSpacing),
          AppListCard(
            onTap: insight.onTap,
            leading: insight.icon,
            showArrow: true,
            child: Text(insight.label, style: AppListCard.labelStyle),
          ),
        ],
      ],
    );
  }

  Future<void> _openOutfitInsights() async {
    if (!await ensureAiConsent(context) || !mounted) return;
    await OutfitInsightsPage.open(context);
  }

  void _addGarment() {
    GarmentUploadHelper.showAddClothingDialog(
      context,
      onAdded: (g) => ref.read(garmentsProvider.notifier).addGarment(g),
    );
  }

  Future<void> _navigate(Future<void> Function() open) async {
    if (_navigating) return;
    _navigating = true;
    try {
      await open();
    } finally {
      _navigating = false;
    }
  }

  Future<void> _openGarment(int id) =>
      openAssistantGarment(context, ref, id, onAskAssistant: _attach);

  void _showGarmentCardMenu(Garment garment) => _showCardMenu(
    title: garment.name.isEmpty ? _l10n.navCloset : garment.name,
    attachment: AssistantGarmentAttachment.of(garment),
    openDetails: () => _openGarment(garment.id!),
  );

  void _showOutfitCardMenu(Outfit outfit) {
    final title = _outfitTitle(outfit);
    _showCardMenu(
      title: title,
      attachment: AssistantOutfitAttachment.of(outfit, title: title),
      openDetails: () => openAssistantOutfitCard(
        context,
        ref,
        outfit,
        onAskAssistant: _attach,
      ),
    );
  }

  void _showCardMenu({
    required String title,
    required AssistantAttachment attachment,
    required Future<void> Function() openDetails,
  }) => _navigate(() async {
    _voice.stop();
    final action = await showAssistantCardSheet(context, title: title);
    if (action == null || !mounted) return;
    switch (action) {
      case AssistantCardAction.addToMessage:
        _attach(attachment);
      case AssistantCardAction.viewDetails:
        await openDetails();
    }
  });

  /// Adds a garment or outfit to the message being written.
  void _attach(AssistantAttachment attachment) {
    if (!mounted) return;
    final json = attachment.toJson();
    if (_attachments.any((a) => mapEquals(a.toJson(), json))) {
      showAppSnackBar(context, _l10n.assistantAlreadyAttached);
      return;
    }
    if (_attachments.length >= _maxAttachments) {
      showAppSnackBar(context, _l10n.assistantAttachmentLimit(_maxAttachments));
      return;
    }
    _setAttachments([..._attachments, attachment]);
  }

  String _outfitTitle(Outfit outfit, {String? groupName}) => outfitDisplayTitle(
    _l10n,
    groupName: groupName,
    name: outfit.name,
    seasons: outfit.seasons,
    style: outfit.style,
  );

  Future<void> _showVoiceProblem(VoiceDictationProblem problem) async {
    if (!mounted) return;
    if (problem != VoiceDictationProblem.permissionDenied) {
      showAppSnackBar(context, switch (problem) {
        VoiceDictationProblem.unavailable => _l10n.assistantVoiceUnavailable,
        VoiceDictationProblem.noConnection => _l10n.errorNoConnection,
        VoiceDictationProblem.notHeard => _l10n.assistantVoiceNotHeard,
        _ => _l10n.assistantVoiceFailed,
      });
      return;
    }
    final open = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: _l10n.assistantVoicePermissionTitle,
        body: _l10n.assistantVoicePermissionBody,
        primaryLabel: _l10n.openSettings,
        onPrimary: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (open == true) await Geolocator.openAppSettings();
  }

  /// Only puts it in the message being written: nothing is charged.
  Future<void> _addAttachment() async {
    if (_addingAttachment) return;
    if (_attachments.length >= _maxAttachments) {
      showAppSnackBar(context, _l10n.assistantAttachmentLimit(_maxAttachments));
      return;
    }
    _addingAttachment = true;
    _voice.stop();
    try {
      final source = await showAssistantAttachmentSheet(
        context,
        photos: AppConfig.enableAssistantPhotos,
      );
      if (source == null || !mounted) return;
      switch (source) {
        case AssistantAttachmentSource.camera:
          await _attachPhoto(ImageSource.camera);
        case AssistantAttachmentSource.photos:
          await _attachPhoto(ImageSource.gallery);
        case AssistantAttachmentSource.closet:
          await _attachGarments();
        case AssistantAttachmentSource.outfits:
          await _attachOutfits();
      }
    } finally {
      _addingAttachment = false;
    }
  }

  Future<void> _attachPhoto(ImageSource source) async {
    final path = await pickPhotoFrom(context, source);
    if (path == null || !mounted) return;
    _setAttachments([..._attachments, AssistantPhotoAttachment(path)]);
    unawaited(_uploadPhotos());
  }

  /// Uploads the attached photos ahead of their message, so the backend can
  /// tell what they show and suggest fitting questions. A failure is silent:
  /// sending the message uploads what is left.
  Future<void> _uploadPhotos() async {
    if (_uploadingPhotos ||
        _uploadOnSend ||
        ref.read(assistantChatProvider).disabled) {
      return;
    }
    _uploadingPhotos = true;
    var finished = false;
    try {
      final agreed = await ensureAiConsent(context);
      if (!mounted) return;
      if (!agreed) {
        _uploadOnSend = true;
        finished = true;
        return;
      }
      final chat = ref.read(assistantChatProvider.notifier);
      while (true) {
        final photo = _attachments
            .whereType<AssistantPhotoAttachment>()
            .where((a) => a.id == null && !_failedUploads.contains(a))
            .firstOrNull;
        if (photo == null) {
          finished = true;
          return;
        }
        try {
          final uploaded = await chat.uploadPhoto(
            photo.path!,
            wanted: () => mounted && _attachments.contains(photo),
          );
          if (!mounted) return;
          if (uploaded == null || !_attachments.contains(photo)) continue;
          setState(() {
            _attachments = [
              for (final a in _attachments) identical(a, photo) ? uploaded : a,
            ];
          });
        } on AuthExpiredException {
          if (!mounted) return;
          await AuthExpiredHandler.handle(context);
          return;
        } on SessionChangedException {
          return;
        } catch (e) {
          debugLog('assistant: photo upload failed (${e.runtimeType})');
          if (!mounted) return;
          _failedUploads.add(photo);
        }
      }
    } finally {
      _uploadingPhotos = false;
      if (finished && mounted) {
        _refineSuggestions();
      } else {
        // The session ended, or the page is gone.
        _suggestionsDelay?.cancel();
      }
    }
  }

  /// Holds the questions back while photos upload, since what they show
  /// decides them, but not for long: a slow upload gets the general ones
  /// first.
  void _loadSuggestionsOnceUploaded() {
    final waits =
        _uploadingPhotos &&
        _attachments.every((a) => a is AssistantPhotoAttachment) &&
        _attachments.any((a) => a.toJson() == null);
    if (!waits) {
      _loadSuggestions();
      return;
    }
    _awaitingUpload = true;
    _suggestionsDelay = Timer(_photoUploadWait, _loadSuggestions);
  }

  /// Asks once the photos are up, or again if they got uploaded since the
  /// last time (what they show counts only without other attachments). The
  /// questions on screen then still fit, so they stay until the new ones land.
  void _refineSuggestions() {
    if (_awaitingUpload) {
      _loadSuggestions();
      return;
    }
    if (_uploadingPhotos ||
        _loadingSuggestions ||
        (_suggestionsDelay?.isActive ?? false) ||
        identical(_attachments, _suggestionsFor) ||
        !_attachments.every((a) => a is AssistantPhotoAttachment)) {
      return;
    }
    _loadSuggestions(refining: true);
  }

  Future<void> _viewPhoto(AssistantPhotoAttachment photo) =>
      showFullscreenImageWidget(
        context,
        image: AppImage(
          url: photo.path ?? photo.image?.url,
          cacheKey: photo.path == null ? photo.image?.cacheKey : null,
          fit: BoxFit.contain,
        ),
      );

  Future<void> _attachGarments() async {
    final before = _attachments.whereType<AssistantGarmentAttachment>();
    final picked = await Navigator.of(context).push<List<Garment>>(
      MaterialPageRoute(
        builder: (_) => AssistantGarmentPickerPage(
          initial: {for (final a in before) a.garment.id},
          limit: _maxAttachments - _attachments.length + before.length,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _replaceAttachments<AssistantGarmentAttachment>([
      for (final g in picked) AssistantGarmentAttachment.of(g),
    ], idOf: (a) => a.garment.id);
  }

  Future<void> _attachOutfits() async {
    final before = _attachments.whereType<AssistantOutfitAttachment>();
    final picked = await Navigator.of(context).push<List<PickedOutfit>>(
      MaterialPageRoute(
        builder: (_) => AssistantOutfitPickerPage(
          initial: {for (final a in before) a.outfit.id},
          limit: _maxAttachments - _attachments.length + before.length,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _replaceAttachments<AssistantOutfitAttachment>([
      for (final (:outfit, :groupName) in picked)
        AssistantOutfitAttachment.of(
          outfit,
          title: _outfitTitle(outfit, groupName: groupName),
        ),
    ], idOf: (a) => a.outfit.id);
  }

  /// Makes [picked] the message's attachments of type [T]: one still picked
  /// keeps its place, a new one goes last.
  void _replaceAttachments<T extends AssistantAttachment>(
    List<T> picked, {
    required int Function(T) idOf,
  }) {
    final ids = picked.map(idOf).toSet();
    final kept = [
      for (final a in _attachments)
        if (a is! T || ids.contains(idOf(a))) a,
    ];
    final keptIds = kept.whereType<T>().map(idOf).toSet();
    _setAttachments([
      ...kept,
      for (final a in picked)
        if (!keptIds.contains(idOf(a))) a,
    ]);
  }

  void _sendMessage() {
    _voice.cancel();
    final text = _inputController.text;
    if (text.trim().isEmpty) return;
    _withAiConsent(() {
      // Cleared only once it goes: declining keeps what was typed.
      if (_inputController.text == text) _inputController.clear();
      final attachments = _takeAttachments();
      return ref
          .read(assistantChatProvider.notifier)
          .sendMessage(text, attachments: attachments);
    });
  }

  /// The draft's attachments, as they are when its message goes.
  List<AssistantAttachment> _takeAttachments() {
    final attachments = _attachments;
    _setAttachments(const []);
    return attachments;
  }

  void _setAttachments(List<AssistantAttachment> attachments) {
    setState(() {
      _attachments = attachments;
      _suggestionsOutdated = true;
    });
    _suggestionsRequest++;
    _loadingSuggestions = false;
    _photoKindTimer?.cancel();
    _suggestionsDelay?.cancel();
    _awaitingUpload = false;
    _suggestionsDelay = Timer(
      _suggestionsDebounce,
      _loadSuggestionsOnceUploaded,
    );
  }

  bool _wantsSuggestions(AssistantChatState chat) =>
      chat.isRead && (chat.isEmpty || _attachments.isNotEmpty);

  /// Reads the questions, or clears them where none are wanted. A failure
  /// shows none: they are only a shortcut. [refining] replaces questions that
  /// still fit, so a failure keeps those; [askAgain] allows one more read
  /// while the backend is still looking at a photo.
  Future<void> _loadSuggestions({
    bool refining = false,
    bool askAgain = true,
  }) async {
    _suggestionsDelay?.cancel();
    _awaitingUpload = false;
    _photoKindTimer?.cancel();
    final request = ++_suggestionsRequest;
    final attachments = _suggestionsFor = _attachments;
    _loadingSuggestions = true;
    final chat = ref.read(assistantChatProvider.notifier);
    _suggestionsDay = chat.today;
    var suggestions = refining ? _suggestions : const <AssistantSuggestion>[];
    var imagesPending = false;
    if (_wantsSuggestions(ref.read(assistantChatProvider))) {
      try {
        final read = await chat.getSuggestions(
          attachments,
          apiLocale: LocaleNotifier.apiLocaleFor(
            Localizations.localeOf(context),
          ),
        );
        suggestions = read.items;
        imagesPending = read.imagesPending;
      } on AuthExpiredException {
        if (!mounted) return;
        await AuthExpiredHandler.handle(context);
        return;
      } on SessionChangedException {
        return;
      } catch (e) {
        debugLog('assistant: suggestions failed (${e.runtimeType})');
      }
    } else {
      suggestions = const [];
    }
    if (!mounted || request != _suggestionsRequest) return;
    _loadingSuggestions = false;
    setState(() {
      _suggestions = suggestions;
      _suggestionsOutdated = false;
    });
    _suggestionsTapGuard?.cancel();
    _suggestionsTapGuard = Timer(_suggestionsTapGuardTime, () {});
    if (imagesPending && askAgain) {
      _photoKindTimer = Timer(
        _photoKindDelay,
        () => _loadSuggestions(refining: true, askAgain: false),
      );
    }
    _refineSuggestions();
  }

  /// Whether they were from an earlier day, and are being read again.
  bool _reloadSuggestionsOnNewDay() {
    final day = _suggestionsDay;
    if (day == null ||
        day == ref.read(assistantChatProvider.notifier).today ||
        !ref.read(assistantChatProvider).isBlank) {
      return false;
    }
    setState(() => _suggestionsOutdated = true);
    _loadSuggestions();
    return true;
  }

  /// Puts the question in the field, to be edited or sent.
  void _fillIn(AssistantSuggestion suggestion) {
    if (_suggestionsTapGuard?.isActive ?? false) return;
    _voice.cancel();
    _photoKindTimer?.cancel();
    setState(() => _justFilledIn = true);
    _justFilledInTimer?.cancel();
    _justFilledInTimer = Timer(
      _suggestionsTapGuardTime,
      () => setState(() => _justFilledIn = false),
    );
    _inputController.value = TextEditingValue(
      text: suggestion.text,
      selection: TextSelection.collapsed(offset: suggestion.text.length),
    );
  }

  /// Sent as if typed, with the attachments; what is typed stays.
  void _sendSuggestion(AssistantSuggestion suggestion) {
    if (_suggestionsTapGuard?.isActive ?? false) return;
    // Left open past midnight.
    if (_reloadSuggestionsOnNewDay()) return;
    _voice.stop();
    _withAiConsent(
      () => ref
          .read(assistantChatProvider.notifier)
          .sendMessage(suggestion.text, attachments: _takeAttachments()),
    );
  }

  /// A message goes to the AI with the user's wardrobe, so the first one
  /// asks for consent like every other AI feature.
  Future<void> _withAiConsent(Future<void> Function() send) async {
    if (_sending) return;
    _sending = true;
    try {
      if (!await ensureAiConsent(context) || !mounted) return;
      _uploadOnSend = false;
      unawaited(send());
    } finally {
      _sending = false;
    }
  }
}

class _Shortcut {
  /// An [Icon] or [AppSvgIcon]; the card sizes and tints it.
  final Widget icon;
  final String label;
  final VoidCallback onTap;

  const _Shortcut({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

class _ShortcutCard extends StatelessWidget {
  final _Shortcut shortcut;

  /// The tallest label's height, shared by every card in the grid.
  final double labelHeight;

  const _ShortcutCard(this.shortcut, {required this.labelHeight});

  static const EdgeInsets padding = EdgeInsets.all(16);
  static const TextStyle labelStyle = AppTextStyle.bold16;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimens.cardRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: shortcut.onTap,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTheme(
                data: const IconThemeData(
                  size: AppDimens.iconMediumSize,
                  color: AppColors.icon,
                ),
                child: shortcut.icon,
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: labelHeight),
                child: Text(shortcut.label, style: labelStyle),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
