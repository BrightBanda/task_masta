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

/// Burnt-orange tint / field colours from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart / note_editor.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintLight = Color(0xFFFBEEDD);
const _tintDark = Color(0xFF3A2F24);
const _fieldBgLight = Color(0xFFF2EFE9);
const _fieldBgDark = Color(0xFF3E3832);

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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tint = dark ? _tintDark : _tintLight;
    final state = ref.watch(assistantControllerProvider);
    final controller = ref.read(assistantControllerProvider.notifier);
    final messages = ref.watch(chatMessagesProvider).value ?? const [];

    final proposal = state.proposal;
    // Newest first, because the list is reversed to stay at the bottom.
    final entries = <Widget>[
      if (state.busy)
        const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: _ThinkingDots(),
          ),
        ),
      if (state.error != null)
        Text(state.error!, style: TextStyle(color: scheme.error)),
      if (proposal != null)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, size: 16, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    'Proposed changes',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Nothing changes until you apply.',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              OperationList(proposal.operations),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: state.busy ? null : controller.reject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: StadiumBorder(
                          side: BorderSide(color: scheme.onSurface, width: 1.5),
                        ),
                      ),
                      child: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: state.busy ? null : () => _apply(proposal),
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      for (final m in messages.reversed)
        Align(
          alignment: m.role == ChatRole.user
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 320),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: m.role == ChatRole.user
                  ? scheme.primary
                  : scheme.surfaceContainerLow,
              border: Border.all(
                color: m.role == ChatRole.user
                    ? scheme.primary
                    : scheme.outline,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              m.content,
              style: TextStyle(
                color: m.role == ChatRole.user
                    ? scheme.onPrimary
                    : scheme.onSurface,
              ),
            ),
          ),
        ),
    ];

    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(999),
      borderSide: BorderSide(color: scheme.outline),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome,
                  size: 19,
                  color: scheme.onPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Assistant',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ask about your tasks, or tell me what to change.',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (messages.isNotEmpty)
                TextButton(
                  onPressed: state.busy ? null : controller.clearChat,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurfaceVariant,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: entries.isEmpty
                ? const Center(child: EmptyState('No conversation yet.'))
                : ListView(reverse: true, children: entries),
          ),
          const SizedBox(height: 8),
          PromptSuggestions(enabled: !state.busy, onSelected: _suggest),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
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
                    filled: true,
                    fillColor: dark ? _fieldBgDark : _fieldBgLight,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: fieldBorder,
                    enabledBorder: fieldBorder,
                    focusedBorder: fieldBorder,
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
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton.filled(
                  tooltip: 'Send',
                  onPressed: state.busy ? null : () => _send(),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                  ),
                  icon: const Icon(Icons.arrow_upward, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Native pulsing thinking dots in a tint pill, shown while busy.
///
/// Mirrors the planned thinking-dots Lottie (wired up in a later phase);
/// respects reduced motion by staying static. The controller is disposed
/// with the widget.
class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  var _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!MediaQuery.of(context).disableAnimations) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _dot(int index, Color accent) {
    final phase = (_controller.value + index / 3) % 1;
    final wave = phase < 0.5 ? phase * 2 : 2 - phase * 2;
    return Opacity(
      opacity: 0.35 + 0.65 * wave,
      child: Transform.scale(
        scale: 0.75 + 0.5 * wave,
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tint = dark ? _tintDark : _tintLight;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(999),
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final dots = <Widget>[];
          for (var i = 0; i < 3; i++) {
            if (i > 0) dots.add(const SizedBox(width: 4));
            dots.add(_dot(i, accent));
          }
          return Row(mainAxisSize: MainAxisSize.min, children: dots);
        },
      ),
    );
  }
}
