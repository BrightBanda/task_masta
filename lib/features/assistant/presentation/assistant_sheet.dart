import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/widgets/common.dart';
import '../../inbox/application/inbox_providers.dart';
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
  void initState() {
    super.initState();
    // Opening the chat after a long break starts it fresh.
    Future.microtask(
      () => ref.read(assistantControllerProvider.notifier).expireChat(),
    );
  }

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
      onResult: (result) =>
          setState(() => _input.text = result.recognizedWords),
      listenOptions: stt.SpeechListenOptions(
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
      ),
    );
  }

  Future<void> _send() async {
    if (ref.read(assistantControllerProvider).busy) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;

    final controller = ref.read(assistantControllerProvider.notifier);

    // Huge prompts are offered background processing by a separate worker.
    if (text.length >= AssistantController.hugePromptThreshold) {
      final background = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Process in background?'),
          content: const Text(
            'This is a long prompt. Processing it with a separate AI worker '
            'in the background so you can keep using the app. '
            'A summary will appear in your Inbox when done.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Send normally'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Background'),
            ),
          ],
        ),
      );
      if (background == true && mounted) {
        _input.clear();
        await _processBackground(controller, text);
        return;
      }
      if (!mounted) return;
      _input.clear();
      controller.send(text);
      return;
    }

    _input.clear();
    controller.send(text);
  }

  /// Sends a huge prompt to the worker in the background, then files the summary in the Inbox.
  Future<void> _processBackground(
    AssistantController controller,
    String text,
  ) async {
    final reply = await controller.sendBackground(text);
    if (!mounted) return;

    if (reply == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Background processing failed. Try again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // File the summary in the Inbox so the user can review it later.
    final summary = reply.message.isNotEmpty
        ? reply.message
        : 'Background processing complete: ${reply.operations.length} change(s) proposed.';
    await ref
        .read(inboxRepositoryProvider)
        .add(
          'Background AI summary: $summary\n\nPrompt: ${text.length > 100 ? '${text.substring(0, 100)}…' : text}',
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Background processing done — check your Inbox.'),
        duration: Duration(seconds: 4),
      ),
    );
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: ScreenHeader(
                  'AI Assistant',
                  'Ask about your tasks, or tell me what to change.',
                ),
              ),
              if (messages.isNotEmpty)
                TextButton.icon(
                  onPressed: state.busy ? null : controller.clearChat,
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Clear'),
                ),
            ],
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
