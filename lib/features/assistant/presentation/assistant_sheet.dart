import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/widgets/common.dart';
import '../../tasks/application/task_providers.dart';
import '../application/assistant_controller.dart';
import '../data/chat_table.dart';
import '../domain/proposal.dart';
import 'operation_list.dart';
import 'prompt_suggestions.dart';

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
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notPermanent') {
          setState(() => _isListening = false);
        }
      },
      onError: (error) {
        setState(() => _isListening = false);
      },
    );
    if (!available) {
      return;
    }

    setState(() => _isListening = true);
    _speech.listen(
      onResult: (result) => setState(() => _input.text = result.recognizedWords),
      listenOptions: stt.SpeechListenOptions(
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
      ),
    );
  }

  void _send() {
    if (ref.read(assistantControllerProvider).busy) return;
    final text = _input.text;
    _input.clear();
    ref.read(assistantControllerProvider.notifier).send(text);
  }

  /// A suggestion only fills the box, so it can be changed before sending.
  void _suggest(String prompt) => _input.value = TextEditingValue(
    text: prompt,
    selection: TextSelection.collapsed(offset: prompt.length),
  );

  /// Deleting needs a second yes, on top of Apply.
  Future<void> _apply(Proposal proposal) async {
    final controller = ref.read(assistantControllerProvider.notifier);
    final operations = proposal.operations;
    final all = operations.any((op) => op is DeleteAllTasks);
    final count = all
        ? (ref.read(tasksProvider).value?.length ?? 0)
        : operations.whereType<DeleteTask>().length;
    if (all || count > 0) {
      final what = all
          ? 'ALL your tasks ($count)'
          : '$count ${count == 1 ? 'task' : 'tasks'}';
      final yes = await confirm(
        context,
        'Delete $what? This cannot be undone.',
        'Delete',
      );
      if (!yes || !mounted) return;
    }
    await controller.apply();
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
                onPressed: state.busy ? null : () => _apply(proposal),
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
          const Divider(),
          Expanded(
            child: entries.isEmpty
                ? const Center(child: EmptyState('No conversation yet.'))
                : ListView(reverse: true, children: entries),
          ),
          PromptSuggestions(enabled: !state.busy, onSelected: _suggest),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: 'Ask about your tasks…',
                    suffixIcon: _isListening
                        ? IconButton(
                            tooltip: 'Stop listening',
                            onPressed: _toggleListening,
                            icon: const Icon(Icons.mic_off, color: Colors.red),
                          )
                        : IconButton(
                            tooltip: 'Speak',
                            onPressed: state.busy ? null : _toggleListening,
                            icon: const Icon(Icons.mic),
                          ),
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
