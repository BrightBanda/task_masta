import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/common.dart';
import '../application/assistant_controller.dart';
import '../data/chat_table.dart';
import 'operation_list.dart';

Future<void> showAssistantSheet(BuildContext context) => showFormSheet(
  context,
  const FractionallySizedBox(heightFactor: 0.92, child: _AssistantChat()),
);

class _AssistantChat extends ConsumerStatefulWidget {
  const _AssistantChat();

  @override
  ConsumerState<_AssistantChat> createState() => _AssistantChatState();
}

class _AssistantChatState extends ConsumerState<_AssistantChat> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send([String? preset]) {
    final state = ref.read(assistantControllerProvider);
    if (state.busy) return;
    final text = preset ?? _input.text;
    if (preset == null) _input.clear();
    ref.read(assistantControllerProvider.notifier).send(text);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final state = ref.watch(assistantControllerProvider);
    final controller = ref.read(assistantControllerProvider.notifier);
    final messages = ref.watch(chatMessagesProvider).value ?? const [];

    final proposal = state.proposal;
    // Newest first, because the list is reversed to stay at the bottom.
    final entries = <Widget>[
      if (state.busy)
        const Padding(
          padding: EdgeInsets.all(8),
          child: LinearProgressIndicator(),
        ),
      if (state.error != null)
        Text(state.error!, style: TextStyle(color: scheme.error)),
      if (proposal != null) ...[
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: state.busy ? null : controller.reject,
                child: const Text('Reject'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: state.busy ? null : controller.apply,
                child: const Text('Apply'),
              ),
            ),
          ],
        ),
        OperationList(proposal.operations),
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text('Proposed changes. Nothing changes until you apply.'),
        ),
      ],
      for (final m in messages.reversed)
        Align(
          alignment: m.role == ChatRole.user
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: m.role == ChatRole.user
                  ? scheme.surfaceContainerHighest
                  : null,
              border: Border.all(color: scheme.outline),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(m.content),
          ),
        ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ScreenHeader(
            'AI Assistant',
            'Ask about your tasks, or tell me what to change.',
          ),
          ActionChip(
            label: const Text('Summarise tasks'),
            onPressed: () => _send('Summarise my tasks.'),
          ),
          const Divider(),
          Expanded(
            child: entries.isEmpty
                ? const Center(child: EmptyState('No conversation yet.'))
                : ListView(reverse: true, children: entries),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(
                    hintText: 'Ask about your tasks…',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send',
                onPressed: state.busy ? null : () => _send(),
                icon: const Icon(Icons.arrow_upward),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
