import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Tapping one fills the text box.
const _prompts = [
  'Summarise my tasks',
  'What is due today?',
  'What should I do first?',
  'What is overdue?',
  'What is coming up this week?',
  'Which tasks are high priority?',
];

const _rotateEvery = Duration(seconds: 6);

/// Two faded quick prompts that change every few seconds.
class PromptSuggestions extends StatefulWidget {
  const PromptSuggestions({
    super.key,
    required this.enabled,
    required this.onSelected,
  });

  final bool enabled;
  final ValueChanged<String> onSelected;

  @override
  State<PromptSuggestions> createState() => _PromptSuggestionsState();
}

class _PromptSuggestionsState extends State<PromptSuggestions> {
  late final Timer _timer;
  var _first = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      _rotateEvery,
      (_) => setState(() => _first = (_first + 2) % _prompts.length),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: Row(
        key: ValueKey(_first),
        children: [
          for (var i = _first; i < _first + 2; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: TextButton(
                  onPressed: widget.enabled
                      ? () => widget.onSelected(_prompts[i])
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onSurfaceVariant.withValues(
                      alpha: 0.65,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: scheme.outline.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  child: Text(
                    _prompts[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
