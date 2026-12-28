import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/wardrobe_shell.dart';
import '../../../core/config/app_config.dart';
import '../../../core/providers/agent_status_provider.dart';
import '../../../core/providers/assistant_chat_provider.dart';
import '../../../core/providers/garments_provider.dart';
import '../../../core/providers/outfits_provider.dart';
import '../../../core/providers/points_provider.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/route_observer.dart';
import '../../../data/assistant.dart';
import '../../../data/points.dart';
import '../../../l10n/assistant_error_text.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/agent/agent_avatar.dart';
import '../../widgets/agent/assistant_card_list.dart';
import '../../widgets/agent/assistant_input_bar.dart';
import '../../widgets/agent/assistant_message_bubble.dart';
import '../../widgets/common/buttons/text_action_bar.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/adaptive_side_layout.dart';
import '../../widgets/common/app_svg_icon.dart';
import '../../widgets/common/app_popup_menu.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/nav_bar_tab.dart';
import '../../widgets/common/overlays/ai_consent_dialog.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/section_title.dart';
import '../../widgets/common/wardrobe_nav_bar.dart';
import '../../widgets/garment/garment_upload_helper.dart';
import '../settings/my_outfit_profile_page.dart';
import 'assistant_history_page.dart';
import 'assistant_navigation.dart';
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

  const AssistantPage({super.key, this.onSelectTab});

  @override
  ConsumerState<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends ConsumerState<AssistantPage>
    with WidgetsBindingObserver, RouteAware {
  static const double _avatarSize = 58;

  final _inputController = TextEditingController();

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
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _agentStatus.setAssistantVisible(true);
      ref.read(assistantChatProvider.notifier)
        ..clearPause()
        ..ensureLoaded();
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
    if (_chatEnabled) {
      routeObserver.unsubscribe(this);
      WidgetsBinding.instance.removeObserver(this);
      _agentStatus.setAssistantVisible(false);
    }
    _inputController.dispose();
    super.dispose();
  }

  // A page opened from a card covers the assistant: a reply or action that
  // ends meanwhile is news again.
  @override
  void didPushNext() => _agentStatus.setAssistantVisible(false);

  @override
  void didPopNext() => _agentStatus.setAssistantVisible(true);

  /// A reply cut off while the app was in the background is stored by then.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(assistantChatProvider.notifier)
        ..clearPause()
        ..syncConversation();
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
      body: Column(
        children: [
          Expanded(child: _buildBody(status, chat)),
          if (_chatEnabled)
            AssistantInputBar(
              controller: _inputController,
              maxLength: AssistantChatNotifier.maxMessageLength,
              replying: chat.replying,
              enabled: !chat.disabled,
              caption: _inputCaption(chat),
              onSend: _sendMessage,
              onStop: () =>
                  ref.read(assistantChatProvider.notifier).stopReply(),
              onVoice: AppConfig.enableAssistantVoicePreview
                  ? () =>
                        showAppSnackBar(context, _l10n.assistantVoiceComingSoon)
                  : null,
            ),
        ],
      ),
    );
  }

  List<Widget> _buildToolbarActions(AssistantChatState chat) {
    return [
      AppPopupMenu<_ToolbarAction>(
        variant: AppPopupMenuVariant.toolbar,
        onSelected: (action) => switch (action) {
          _ToolbarAction.newConversation =>
            ref.read(assistantChatProvider.notifier).startNewConversation(),
          _ToolbarAction.history => AssistantHistoryPage.open(context),
        },
        items: [
          AppPopupMenu.item(
            value: _ToolbarAction.newConversation,
            icon: Icons.add_comment_outlined,
            label: _l10n.assistantMenuNewChat,
            enabled: !chat.isEmpty,
          ),
          AppPopupMenu.item(
            value: _ToolbarAction.history,
            icon: Icons.history,
            label: _l10n.assistantHistory,
          ),
        ],
      ),
    ];
  }

  Widget _buildBody(AgentStatus status, AssistantChatState chat) {
    if (chat.loading && chat.isEmpty) {
      return const Center(child: AppSpinner());
    }
    if (chat.isEmpty) return _buildStart(status, chat);
    return _buildConversation(chat);
  }

  Widget _buildStart(AgentStatus status, AssistantChatState chat) {
    // Outfit Insights has nothing to analyse without an outfit.
    final hasOutfits = ref.watch(outfitsProvider).value?.isNotEmpty ?? false;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        _chatEnabled ? 24 : 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (chat.loadError != null &&
            chat.loadError is! AuthExpiredException) ...[
          _buildLoadFailure(chat),
          const SizedBox(height: AppDimens.titleGap),
        ],
        _buildGreeting(status),
        const SizedBox(height: AppDimens.titleGap),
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

  Widget _buildConversation(AssistantChatState chat) {
    final messages = chat.messages;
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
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
              attachments: message.cards.isEmpty
                  ? null
                  : AssistantCardList(
                      cards: message.cards,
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
                        ),
                      ),
                      onGarmentTap: (id) => _navigate(
                        () => openAssistantGarment(context, ref, id),
                      ),
                      onOutfitTap: (outfit) => _navigate(
                        () => openAssistantOutfitCard(context, ref, outfit),
                      ),
                      isActionBusy: (action) =>
                          chat.actionsInFlight.contains(action.id),
                      actionErrorText: (action) =>
                          _actionErrorText(action, chat),
                      onConfirmAction: _confirmAction,
                      onCancelAction: (action) => ref
                          .read(assistantChatProvider.notifier)
                          .cancelAction(action),
                    ),
            ),
          );
        },
      ),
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
  /// paused, or not enough points.
  VoidCallback? _retryFor(AssistantMessage message, AssistantChatState chat) {
    if (message.status != AssistantMessageStatus.failed) return null;
    if (chat.replying || chat.disabled) return null;
    if (message.errorCode == insufficientPointsErrorCode) return null;
    return () => _withAiConsent(
      () => ref.read(assistantChatProvider.notifier).retryMessage(message),
    );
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

  /// A try-on or styling advice sends photos and garments to the AI, and a
  /// try-on needs the virtual model, as everywhere else in the app.
  Future<void> _confirmAction(AssistantAction action) async {
    if (_confirmingAction) return;
    _confirmingAction = true;
    try {
      final kind = action.kind;
      if (kind == AssistantActionKind.tryOn ||
          kind == AssistantActionKind.outfitAdvice) {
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

  /// The pause, today's free messages left, or once they're used up, the
  /// price of a message.
  String? _inputCaption(AssistantChatState chat) {
    if (chat.disabled) return _l10n.assistantPaused;
    final points = ref.watch(pointsProvider).value;
    final freeLeft =
        chat.freeLeftToday ??
        points?.freeLeftTodayOf(PointsAction.assistantMessage);
    if (freeLeft == null) return null;
    if (freeLeft > 0) return _l10n.assistantFreeMessagesLeft(freeLeft);
    final cost = points?.costOf(PointsAction.assistantMessage);
    if (cost == null || cost == 0) return null;
    return _l10n.assistantMessageCost(cost);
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

  void _sendMessage() {
    final text = _inputController.text;
    if (text.trim().isEmpty) return;
    _withAiConsent(() {
      // Cleared only once it goes: declining keeps what was typed.
      if (_inputController.text == text) _inputController.clear();
      return ref.read(assistantChatProvider.notifier).sendMessage(text);
    });
  }

  /// A message goes to the AI with the user's wardrobe, so the first one
  /// asks for consent like every other AI feature.
  Future<void> _withAiConsent(Future<void> Function() send) async {
    if (_sending) return;
    _sending = true;
    try {
      if (!await ensureAiConsent(context) || !mounted) return;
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

enum _ToolbarAction { newConversation, history }
