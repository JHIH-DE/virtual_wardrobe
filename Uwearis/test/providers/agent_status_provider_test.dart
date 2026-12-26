import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uwearis/core/providers/agent_status_provider.dart';
import 'package:uwearis/core/providers/assistant_chat_provider.dart';
import 'package:uwearis/data/assistant.dart';

import '../helpers/assistant_fakes.dart';

/// Lets a test set the chat state the status follows.
class _ScriptedChatNotifier extends AssistantChatNotifier {
  @override
  AssistantChatState build() => const AssistantChatState(loaded: true);

  void emit(AssistantChatState next) => state = next;
}

void main() {
  late ProviderContainer container;
  late _ScriptedChatNotifier chat;
  late AgentStatusNotifier status;

  AgentStatus read() => container.read(agentStatusProvider);

  final proposal = assistantActionMessage(2, assistantAction(30));

  setUp(() {
    container = ProviderContainer(
      overrides: [
        assistantChatProvider.overrideWith(_ScriptedChatNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    status = container.read(agentStatusProvider.notifier);
    chat =
        container.read(assistantChatProvider.notifier) as _ScriptedChatNotifier;
  });

  test('a streaming reply is working; one ending with a new proposal away '
      'from the assistant is ready', () {
    chat.emit(const AssistantChatState(loaded: true, replying: true));
    expect(read(), AgentStatus.working);

    chat.emit(AssistantChatState(loaded: true, messages: [proposal]));
    expect(read(), AgentStatus.ready);

    status.setAssistantVisible(true);
    expect(read(), AgentStatus.idle);
  });

  test('a reply ending on the assistant page, or with nothing to confirm, '
      'goes back to idle', () {
    status.setAssistantVisible(true);
    chat.emit(const AssistantChatState(loaded: true, replying: true));
    chat.emit(AssistantChatState(loaded: true, messages: [proposal]));
    expect(read(), AgentStatus.idle);

    status.setAssistantVisible(false);
    chat.emit(
      AssistantChatState(loaded: true, replying: true, messages: [proposal]),
    );
    expect(read(), AgentStatus.working);
    chat.emit(AssistantChatState(loaded: true, messages: [proposal]));
    expect(read(), AgentStatus.idle);
  });

  test('a confirmed action is working while it runs and ready once it '
      'ends away from the assistant', () {
    chat.emit(
      AssistantChatState(
        loaded: true,
        messages: [proposal],
        actionsInFlight: const {30},
      ),
    );
    expect(read(), AgentStatus.working);

    status.markAgentSeen();
    expect(read(), AgentStatus.working);

    final done = assistantActionMessage(
      2,
      assistantAction(30, status: AssistantActionStatus.succeeded),
    );
    chat.emit(AssistantChatState(loaded: true, messages: [done]));
    expect(read(), AgentStatus.ready);
  });

  test('hiding the assistant changes nothing until something ends', () {
    status.setAssistantVisible(true);
    status.setAssistantVisible(false);
    expect(read(), AgentStatus.idle);
  });
}
