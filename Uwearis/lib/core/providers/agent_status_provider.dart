import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/assistant.dart';
import 'assistant_chat_provider.dart';

/// What the nav bar's assistant entry shows.
enum AgentStatus {
  idle,

  /// An important suggestion the user hasn't seen yet.
  newSuggestion,

  /// Running a task the user handed over.
  working,

  /// A task finished and waits to be viewed or confirmed.
  ready,
}

final agentStatusProvider = NotifierProvider<AgentStatusNotifier, AgentStatus>(
  AgentStatusNotifier.new,
);

/// Follows [assistantChatProvider]: [AgentStatus.working] while a reply
/// streams or a confirmed action runs; when that ends away from the
/// assistant with something to look at (a new proposal, an action's
/// outcome), [AgentStatus.ready].
class AgentStatusNotifier extends Notifier<AgentStatus> {
  bool _assistantVisible = false;

  @override
  AgentStatus build() {
    ref.listen(assistantChatProvider, _followAssistant);
    return AgentStatus.idle;
  }

  void setAgentStatus(AgentStatus status) => state = status;

  /// Opening the assistant shows what [AgentStatus.newSuggestion] and
  /// [AgentStatus.ready] pointed at; a running task keeps its state.
  void markAgentSeen() {
    if (state != AgentStatus.working) state = AgentStatus.idle;
  }

  /// Whether the assistant page is on screen. Hiding it changes no state,
  /// so it is safe from a widget's `dispose`.
  void setAssistantVisible(bool visible) {
    _assistantVisible = visible;
    if (visible) markAgentSeen();
  }

  void _followAssistant(AssistantChatState? previous, AssistantChatState next) {
    if (_isBusy(next)) {
      state = AgentStatus.working;
      return;
    }
    if (state != AgentStatus.working) return;
    final hasNews =
        previous != null &&
        (_pendingIds(next).difference(_pendingIds(previous)).isNotEmpty ||
            previous.actionsInFlight.any(
              (id) => !next.actionsInFlight.contains(id),
            ));
    state = hasNews && !_assistantVisible
        ? AgentStatus.ready
        : AgentStatus.idle;
  }

  static bool _isBusy(AssistantChatState chat) =>
      chat.replying || chat.actionsInFlight.isNotEmpty;

  static Set<int> _pendingIds(AssistantChatState chat) => {
    for (final message in chat.messages)
      for (final card in message.cards)
        if (card is AssistantPendingActionCard &&
            card.action.status == AssistantActionStatus.pending)
          card.action.id,
  };
}
