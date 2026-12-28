import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:lucide_icons_flutter/lucide_icons_400.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/providers/assistant_chat_provider.dart';
import '../../../core/services/api_exception.dart';
import '../../../core/services/assistant_service.dart';
import '../../../core/services/auth_handler.dart';
import '../../../core/services/base_service.dart';
import '../../../core/utils/api_error_text.dart';
import '../../../core/utils/debug_log.dart';
import '../../../data/assistant.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../widgets/common/app_tool_bar.dart';
import '../../widgets/common/cards/app_card_shell.dart';
import '../../widgets/common/cards/app_list_card.dart';
import '../../widgets/common/cards/swipe_action_card.dart';
import '../../widgets/common/cards/swipe_row_list.dart';
import '../../widgets/common/fields/app_search_bar.dart';
import '../../widgets/common/fields/code_point_limit_formatter.dart';
import '../../widgets/common/images/app_spinner.dart';
import '../../widgets/common/overlays/app_snack_bar.dart';
import '../../widgets/common/overlays/confirm_dialog.dart';
import '../../widgets/common/overlays/empty_state_placeholder.dart';
import '../../widgets/common/overlays/error_dialog.dart';
import '../../widgets/common/overlays/error_state_widget.dart';
import '../../widgets/common/overlays/text_input_dialog.dart';
import '../../widgets/common/section_title.dart';

enum _Period { today, yesterday, lastSevenDays, earlier }

/// The user's assistant conversations, most recently active first and
/// grouped by day. A tap
/// opens one on the assistant page; a swipe renames or deletes one.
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
  static const _searchDelay = Duration(milliseconds: 400);
  static const _composingSearchDelay = Duration(milliseconds: 1200);
  static final _latinText = RegExp(r"^[A-Za-z0-9\u00C0-\u024F'’ -]+$");

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchTimer;
  String _query = '';
  String _editedText = '';
  String _editedComposing = '';

  /// The newest read; an older one's reply is dropped.
  int _request = 0;
  final List<AssistantConversation> _items = [];

  /// Being renamed or deleted.
  final Set<int> _busy = {};
  int _loadedPage = 0;

  /// The next read replaces the rows on screen instead of adding to them.
  bool _replaceRows = true;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  AppLocalizations get _l10n => AppLocalizations.of(context);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _searchController.addListener(_onSearchEdited);
    _loadNextPage();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    if (position.pixels > position.maxScrollExtent - 400) _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loading || !_hasMore) return;
    final request = ++_request;
    final page = _loadedPage + 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await AssistantService().getConversations(
        page: page,
        size: _pageSize,
        query: _query,
      );
      if (!mounted || request != _request) return;
      setState(() {
        if (_replaceRows) _items.clear();
        _replaceRows = false;
        final known = _items.map((c) => c.id).toSet();
        _items.addAll(result.items.where((c) => !known.contains(c.id)));
        _loadedPage = page;
        _hasMore = result.hasMore && result.items.isNotEmpty;
      });
    } on AuthExpiredException {
      if (!mounted) return;
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      // Whatever ended the session owns the screen.
    } catch (e) {
      debugLog('AssistantHistoryPage: load failed (${e.runtimeType})');
      if (!mounted || request != _request) return;
      setState(() {
        // What's on screen may belong to another search.
        if (_replaceRows) _items.clear();
        _error = e;
      });
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  /// Reads page 1 again, dropping any read in flight. The rows on screen
  /// stay until it answers.
  Future<void> _reload() async {
    _request++;
    _loading = false;
    _loadedPage = 0;
    _replaceRows = true;
    _hasMore = true;
    await _loadNextPage();
  }

  /// After a rename or delete: a read already in flight may answer with the
  /// list from before it.
  void _restartRead() {
    if (!_loading) return;
    _request++;
    _loading = false;
    _loadNextPage();
  }

  /// Listens to the controller, not `onChanged`, which doesn't fire when an
  /// IME commits its text unchanged.
  void _onSearchEdited() {
    final value = _searchController.value;
    final text = value.text;
    final composing =
        value.isComposingRangeValid && !value.composing.isCollapsed
        ? value.composing.textInside(text)
        : '';
    // Cursor moves notify too.
    if (text == _editedText && composing == _editedComposing) return;
    _editedText = text;
    _editedComposing = composing;

    _searchTimer?.cancel();
    if (text.trim().isEmpty) {
      _search(text);
    } else if (composing.isEmpty) {
      _searchTimer = Timer(_searchDelay, () => _search(text));
    } else if (defaultTargetPlatform == TargetPlatform.android &&
        _latinText.hasMatch(composing)) {
      // Android keyboards compose plain English words too, so waiting for the
      // commit would never search; the longer pause is for Pinyin.
      _searchTimer = Timer(_composingSearchDelay, () => _search(text));
    }
  }

  void _search(String text) {
    _searchTimer?.cancel();
    final query = CodePointLimitFormatter.truncate(
      text.trim(),
      AssistantService.maxSearchLength,
    );
    if (query == _query) return;
    _query = query;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final openId = ref.watch(
      assistantChatProvider.select((s) => s.conversationId),
    );
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppToolBar(title: _l10n.assistantHistory),
      body: Column(
        children: [
          if (_items.isNotEmpty ||
              _query.isNotEmpty ||
              _loading ||
              _error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppSearchBar(
                controller: _searchController,
                hint: _l10n.assistantHistorySearchHint,
                maxLength: AssistantService.maxSearchLength,
                onSubmitted: _search,
              ),
            ),
          Expanded(child: _buildBody(openId)),
        ],
      ),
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
        icon: _query.isEmpty
            ? LucideIcons400.messageSquare
            : LucideIcons400.search,
        message: _query.isEmpty
            ? _l10n.assistantHistoryEmpty
            : _l10n.assistantHistoryNoResults,
        fillAvailableSpace: true,
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        controller: _scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          24 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          for (final (i, MapEntry(key: period, value: conversations))
              in _byPeriod().entries.indexed) ...[
            if (i > 0) const SizedBox(height: 24),
            _buildPeriod(period, conversations, openId),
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

  /// Keeps the backend's order; periods without a conversation are left out.
  Map<_Period, List<AssistantConversation>> _byPeriod() {
    final groups = <_Period, List<AssistantConversation>>{};
    for (final conversation in _items) {
      (groups[_periodOf(conversation)] ??= []).add(conversation);
    }
    return {for (final period in _Period.values) period: ?groups[period]};
  }

  static DateTime? _localTimeOf(AssistantConversation conversation) =>
      (conversation.updatedAt ?? conversation.createdAt)?.toLocal();

  static _Period _periodOf(AssistantConversation conversation) {
    final time = _localTimeOf(conversation);
    if (time == null) return _Period.earlier;
    final now = DateTime.now();
    // Calendar days in UTC, so a daylight-saving day still counts as one.
    final days = DateTime.utc(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime.utc(time.year, time.month, time.day)).inDays;
    return switch (days) {
      <= 0 => _Period.today,
      1 => _Period.yesterday,
      <= 7 => _Period.lastSevenDays,
      _ => _Period.earlier,
    };
  }

  Widget _buildPeriod(
    _Period period,
    List<AssistantConversation> conversations,
    int? openId,
  ) {
    return Column(
      key: ValueKey(period),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: SectionTitle(
            switch (period) {
              _Period.today => _l10n.assistantHistoryToday,
              _Period.yesterday => _l10n.assistantHistoryYesterday,
              _Period.lastSevenDays => _l10n.assistantHistoryLastSevenDays,
              _Period.earlier => _l10n.assistantHistoryEarlier,
            },
            style: AppTextStyle.bold14.copyWith(color: AppColors.textSecondary),
          ),
        ),
        AppCardShell(
          padding: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: SwipeRowList(
            rows: [
              for (final conversation in conversations)
                _buildRow(
                  conversation,
                  period: period,
                  isOpen: conversation.id == openId,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRow(
    AssistantConversation conversation, {
    required _Period period,
    required bool isOpen,
  }) {
    return SwipeActionCard(
      key: ValueKey(conversation.id),
      enabled: !_busy.contains(conversation.id),
      slidingColor: AppColors.headerChipBackground,
      actions: [
        SwipeAction(
          icon: Icons.edit_outlined,
          label: _l10n.rename,
          onPressed: () => _showRenameDialog(conversation),
        ),
        SwipeAction(
          icon: Icons.delete_outline,
          label: _l10n.delete,
          backgroundColor: AppColors.error,
          onPressed: () => _deleteConversation(conversation),
        ),
      ],
      child: AppListCard(
        onTap: () => _openConversation(conversation),
        variant: AppListCardVariant.listItem,
        minHeight: 64,
        summaryAsTag: isOpen,
        summary: isOpen
            ? _l10n.assistantHistoryCurrent
            : _timeLabel(conversation, period),
        child: Text(
          conversation.title ?? _l10n.assistantNewConversation,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppListCard.labelStyle,
        ),
      ),
    );
  }

  String? _timeLabel(AssistantConversation conversation, _Period period) {
    final time = _localTimeOf(conversation);
    if (time == null) return null;
    final locale = _l10n.localeName;
    final format = switch (period) {
      _Period.today || _Period.yesterday => DateFormat.Hm(locale),
      _ when time.year == DateTime.now().year => DateFormat.MMMd(locale),
      _ => DateFormat.yMMMd(locale),
    };
    return format.format(time);
  }

  void _openConversation(AssistantConversation conversation) {
    final chat = ref.read(assistantChatProvider.notifier);
    if (ref.read(assistantChatProvider).conversationId != conversation.id) {
      chat.openConversation(conversation.id);
    }
    Navigator.of(context).pop();
  }

  Future<void> _showRenameDialog(AssistantConversation conversation) async {
    final title = await showTextInputDialog(
      context,
      title: _l10n.assistantRenameConversation,
      hint: _l10n.assistantConversationNameHint,
      initialValue: conversation.title ?? '',
      maxLength: AssistantService.maxTitleLength,
    );
    if (title == null || !mounted) return;
    await _renameConversation(conversation, title);
  }

  Future<void> _renameConversation(
    AssistantConversation conversation,
    String title,
  ) async {
    if (_busy.contains(conversation.id)) return;
    setState(() => _busy.add(conversation.id));
    _replaceConversation(conversation.copyWith(title: title));
    final chat = ref.read(assistantChatProvider.notifier);
    try {
      final renamed = await AssistantService().renameConversation(
        conversation.id,
        title: title,
      );
      if (!mounted) return;
      _replaceConversation(renamed);
      _restartRead();
    } on AuthExpiredException {
      if (!mounted) return;
      _replaceConversation(conversation);
      await AuthExpiredHandler.handle(context);
    } on SessionChangedException {
      if (mounted) _replaceConversation(conversation);
    } catch (e) {
      debugLog('AssistantHistoryPage: rename failed (${e.runtimeType})');
      if (e is ApiException &&
          e.errorCode == AssistantService.conversationNotFound) {
        await chat.forgetConversation(conversation.id);
        if (!mounted) return;
        _removeConversation(conversation);
        showAppSnackBar(context, _l10n.assistantConversationNoLongerExists);
        return;
      }
      if (!mounted) return;
      _replaceConversation(conversation);
      showErrorDialog(
        context,
        message: apiErrorMessage(
          _l10n,
          e,
          fallback: _l10n.assistantRenameConversationFailed,
        ),
        onRetry: () => _renameConversation(conversation, title),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(conversation.id));
    }
  }

  void _replaceConversation(AssistantConversation conversation) {
    final index = _items.indexWhere((c) => c.id == conversation.id);
    if (index >= 0) setState(() => _items[index] = conversation);
  }

  void _removeConversation(AssistantConversation conversation) {
    setState(() => _items.removeWhere((c) => c.id == conversation.id));
    // The rows after it moved up one, so the next page would skip one: go
    // back to the last page still whole. Rows read twice are dropped.
    if (!_replaceRows) {
      _loadedPage = math.min(_loadedPage, _items.length ~/ _pageSize);
    }
    _restartRead();
    // The rows left may no longer fill the screen, so can't be scrolled.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollController.hasClients ? _onScroll() : _loadNextPage();
    });
  }

  Future<void> _deleteConversation(AssistantConversation conversation) async {
    if (_busy.contains(conversation.id)) return;
    setState(() => _busy.add(conversation.id));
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
      _removeConversation(conversation);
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
      if (mounted) setState(() => _busy.remove(conversation.id));
    }
  }
}
