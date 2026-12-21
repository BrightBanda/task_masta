import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../tasks/application/task_providers.dart';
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
  const AssistantState({this.busy = false, this.error, this.proposal});

  final bool busy;
  final String? error;

  /// Waiting for the user to apply or reject.
  final Proposal? proposal;
}

class AssistantController extends Notifier<AssistantState> {
  @override
  AssistantState build() => const AssistantState();

  ChatRepository get _chat => ref.read(chatRepositoryProvider);

  Future<void> send(String text) async {
    if (state.busy || text.trim().isEmpty) return;
    state = const AssistantState(busy: true);
    try {
      final history = await _chat.getAll();
      await _chat.add(ChatRole.user, text.trim());
      final tasks = await ref.read(taskRepositoryProvider).getAll();
      final reply = await ref
          .read(assistantApiProvider)
          .chat(
            text.trim(),
            tasks: tasks.take(200).toList(),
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
