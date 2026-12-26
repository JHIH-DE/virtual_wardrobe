import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimens.dart';
import '../../../core/providers/assistant_chat_provider.dart';
import '../../../core/services/assistant_service.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/cards/swipe_action_card.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/common/overlays/error_state_widget.dart';

/// The user's assistant conversations, most recently active first. A tap
/// opens one on the assistant page; a swipe deletes one.
class AssistantHistoryPage extends ConsumerStatefulWidget {
  const AssistantHistoryPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const AssistantHistoryPage()));

  @override
  ConsumerState<AssistantHistoryPage> createState() =>
      _AssistantHistoryPageState();
}

class _AssistantHistoryPageState extends ConsumerState<AssistantHistoryPage> {
  static const _pageSize = 20;

  final _scrollController = ScrollController();
  final List<AssistantConversation> _items = [];
  final Set<int> _deleting = {};
  int _loadedPage = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadNextPage();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels > position.maxScrollExtent - 400) _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await AssistantService().getConversations(
        page: _loadedPage + 1,
        size: _pageSize,
      );
      if (!mounted) return;
      final known = _items.map((c) => c.id).toSet();
      setState(() {
        _items.addAll(page.items.where((c) => !known.contains(c.id)));
        _loadedPage = page.page;
        _hasMore = page.hasMore && page.items.isNotEmpty;
      });
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Whatever ended the session owns the screen.
    } catch (e) {
      debugLog('AssistantHistoryPage: load failed (${e.runtimeType})');
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reload() async {
    if (_loading) return;
    setState(() {
      _items.clear();
      _loadedPage = 0;
      _hasMore = true;
    });
    await _loadNextPage();
  }

  @override
  Widget build(BuildContext context) {
    final openId = ref.watch(
      assistantChatProvider.select((s) => s.conversationId),
    );
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(title: _l10n.assistantHistory),
      body: _buildBody(openId),
    );
  }

  Widget _buildBody(int? openId) {
    final error = _error;
    if (_items.isEmpty) {
      if (error != null) {
        return Center(
          child: ErrorStateWidget(error: error, onRetry: _loadNextPage),
        );
      }
      if (_loading) return const Center(child: AppSpinner());
      return EmptyStatePlaceholder(
        icon: LucideIcons400.messageSquare,
        message: _l10n.assistantHistoryEmpty,
        fillAvailableSpace: true,
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final (i, conversation) in _items.indexed) ...[
            if (i > 0) const SizedBox(height: AppDimens.cardSpacing),
            _buildRow(conversation, isOpen: conversation.id == openId),
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: AppSpinner(size: 24, strokeWidth: 3)),
            )
          else if (error != null)
            ErrorStateWidget(error: error, onRetry: _loadNextPage),
        ],
      ),
    );
  }

  Widget _buildRow(AssistantConversation conversation, {required bool isOpen}) {
    return SwipeActionCard(
      key: ValueKey(conversation.id),
      enabled: !_deleting.contains(conversation.id),
      actions: [
        SwipeAction(
          icon: LucideIcons400.trash2,
          label: _l10n.delete,
          backgroundColor: AppColors.error,
          onPressed: () => _deleteConversation(conversation),
        ),
      ],
      child: AppListCard(
        onTap: () => _openConversation(conversation),
        showArrow: true,
        summary: isOpen ? _l10n.assistantHistoryCurrent : _dateOf(conversation),
        child: Text(
          conversation.title ?? _l10n.assistantNewConversation,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppListCard.labelStyle,
        ),
      ),
    );
  }

  String? _dateOf(AssistantConversation conversation) {
    final time = conversation.updatedAt ?? conversation.createdAt;
    if (time == null) return null;
    final local = time.toLocal();
    final now = DateTime.now();
    final sameDay =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    return sameDay
        ? DateFormat.Hm(_l10n.localeName).format(local)
        : DateFormat.MMMd(_l10n.localeName).format(local);
  }

  void _openConversation(AssistantConversation conversation) {
    final chat = ref.read(assistantChatProvider.notifier);
    if (ref.read(assistantChatProvider).conversationId != conversation.id) {
      chat.openConversation(conversation.id);
    }
    Navigator.of(context).pop();
  }

  Future<void> _deleteConversation(AssistantConversation conversation) async {
    if (_deleting.contains(conversation.id)) return;
    setState(() => _deleting.add(conversation.id));
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: _l10n.assistantDeleteConversationTitle,
        body: _l10n.assistantDeleteConversationBody,
        confirmLabel: _l10n.delete,
        destructive: true,
      );
      if (!confirmed || !mounted) return;
      final chat = ref.read(assistantChatProvider.notifier);
      await AssistantService().deleteConversation(conversation.id);
      await chat.forgetConversation(conversation.id);
      if (!mounted) return;
      setState(() => _items.removeWhere((c) => c.id == conversation.id));
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Whatever ended the session owns the screen.
    } catch (e) {
      debugLog('AssistantHistoryPage: delete failed (${e.runtimeType})');
      if (!mounted) return;
      showAppSnackBar(
        context,
        apiErrorMessage(
          _l10n,
          e,
          fallback: _l10n.assistantDeleteConversationFailed,
        ),
      );
    } finally {
      if (mounted) setState(() => _deleting.remove(conversation.id));
    }
  }
}
