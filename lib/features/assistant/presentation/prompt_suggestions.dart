import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Burnt-orange tint pill from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintLight = Color(0xFFFBEEDD);
const _tintDark = Color(0xFF3A2F24);
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);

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
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tint = dark ? _tintDark : _tintLight;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: Row(
        key: ValueKey(_first),
        children: [
          for (var i = _first; i < _first + 2; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: TextButton.icon(
                  onPressed: widget.enabled
                      ? () => widget.onSelected(_prompts[i])
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: tintText,
                    backgroundColor: tint,
                    disabledForegroundColor: tintText.withValues(alpha: 0.55),
                    disabledBackgroundColor: tint,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    shape: const StadiumBorder(),
                  ),
                  icon: Icon(Icons.auto_awesome, size: 14, color: accent),
                  label: Text(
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
