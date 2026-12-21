import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_enums.dart';
import '../data/assistant_api.dart';
import '../data/chat_repository.dart';
import '../data/chat_table.dart';
import '../domain/proposal.dart';
import 'apply_proposal.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(databaseProvider)),
);

final chatMessagesProvider = StreamProvider<List<ChatMessage>>(
  (ref) => ref.watch(chatRepositoryProvider).watchAll(),
);

class AssistantState {
  const AssistantState({this.busy = false, this.backgroundBusy = false, this.error, this.proposal});

  final bool busy;
  final bool backgroundBusy;
  final String? error;

  /// Waiting for the user to apply or reject.
  final Proposal? proposal;

  AssistantState copyWith({
    bool? busy,
    bool? backgroundBusy,
    String? error,
    Proposal? proposal,
  }) {
    return AssistantState(
      busy: busy ?? this.busy,
      backgroundBusy: backgroundBusy ?? this.backgroundBusy,
      error: error,
      proposal: proposal ?? this.proposal,
    );
  }
}

class AssistantController extends Notifier<AssistantState> {
  @override
  AssistantState build() => const AssistantState();

  ChatRepository get _chat => ref.read(chatRepositoryProvider);

  // Messages handled locally so we never burn an AI call on small talk.
  static const _trivial = {
    'hi',
    'hello',
    'hey',
    'yo',
    'thanks',
    'thank you',
    'ok',
    'okay',
    'sup',
  };

  Future<void> send(String text) async {
    final trimmed = text.trim();
    if (state.busy || trimmed.isEmpty) return;

    final low = trimmed.toLowerCase();
    if (_trivial.contains(low)) {
      await _chat.add(ChatRole.assistant, "Hello! Ask me about your tasks.");
      state = const AssistantState();
      return;
    }

    state = const AssistantState(busy: true);
    try {
      final history = await _chat.getAll();
      await _chat.add(ChatRole.user, trimmed);
      final all = await ref.read(taskRepositoryProvider).getAll();
      // Only send unfinished tasks — completed ones bloat the prompt.
      final tasks = all
          .where((t) => t.status != TaskStatus.completed)
          .take(50)
          .toList();
      final reply = await ref
          .read(assistantApiProvider)
          .chat(
            trimmed,
            tasks: tasks,
            history: history.length > 6
                ? history.sublist(history.length - 6)
                : history,
          );
      if (reply.message.isNotEmpty) {
        await _chat.add(ChatRole.assistant, reply.message);
      }
      state = AssistantState(proposal: reply.operations.isEmpty ? null : reply);
    } catch (e) {
      state = AssistantState(error: '$e');
    }
  }

  /// Threshold above which a prompt is considered "huge" and offered background processing.
  static const int hugePromptThreshold = 300;

  /// Sends a huge prompt to the Kilo model in the background.
  /// Returns the proposal, or null on failure.
  Future<Proposal?> sendBackground(String text) async {
    final trimmed = text.trim();
    if (state.busy || trimmed.isEmpty) return null;

    state = state.copyWith(busy: true, backgroundBusy: true);
    try {
      final history = await _chat.getAll();
      await _chat.add(ChatRole.user, trimmed);
      final all = await ref.read(taskRepositoryProvider).getAll();
      final tasks = all
          .where((t) => t.status != TaskStatus.completed)
          .take(50)
          .toList();
      final reply = await ref
          .read(assistantApiProvider)
          .background(
            trimmed,
            tasks: tasks,
            history: history.length > 6
                ? history.sublist(history.length - 6)
                : history,
          );
      return reply;
    } catch (e) {
      state = state.copyWith(error: '$e');
      return null;
    } finally {
      state = state.copyWith(busy: false, backgroundBusy: false);
    }
  }

  Future<void> apply() async {
    final proposal = state.proposal;
    if (proposal == null || state.busy) return;
    state = AssistantState(busy: true, proposal: proposal);
    try {
      await ref.read(proposalApplierProvider).apply(proposal.operations);
      await _chat.add(ChatRole.assistant, 'Changes applied.');
      state = const AssistantState();
    } catch (e) {
      state = AssistantState(error: '$e', proposal: proposal);
    }
  }

  Future<void> reject() async {
    state = const AssistantState();
    await _chat.add(ChatRole.assistant, 'Rejected. Nothing was changed.');
  }
}

final assistantControllerProvider =
    NotifierProvider<AssistantController, AssistantState>(
      AssistantController.new,
    );
