import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_filters.dart';
import '../../tasks/presentation/task_editor.dart';
import 'day_view.dart';
import 'month_view.dart';
import 'week_view.dart';

enum _Mode { month, week, day }

/// Warm-grey segmented track (light / derived dark).
const _trackLight = Color(0xFFE9E2D8);
const _trackDark = Color(0xFF3E3832);

/// Tinted-pill text (light / derived dark).
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  var _mode = _Mode.month;
  var _selected = dateOnly(DateTime.now());

  void _select(DateTime date) => setState(() => _selected = date);

  void _move(int step) => _select(switch (_mode) {
    _Mode.month => DateTime(_selected.year, _selected.month + step, 1),
    _Mode.week => addDays(_selected, 7 * step),
    _Mode.day => addDays(_selected, step),
  });

  /// Period label under the "Calendar" heading. Plain text: there is no
  /// month picker, so no dropdown affordance is faked.
  String get _subtitle => switch (_mode) {
    _Mode.month || _Mode.week => DateFormat('MMMM yyyy').format(_selected),
    _Mode.day => DateFormat('EEEE, d MMMM').format(_selected),
  };

  void _showUnscheduled(List<Task> unscheduled) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => ListView(
      shrinkWrap: true,
      children: [
        for (final t in unscheduled)
          ListTile(
            title: Text(t.title),
            onTap: () {
              Navigator.pop(sheet);
              openTaskEditor(context, task: t);
            },
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final unscheduled = tasks
        .where((t) => t.isUnscheduled && !t.isDone)
        .toList();
    void open(Task t) => openTaskEditor(context, task: t);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ScreenHeader('Calendar', _subtitle),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SegmentedControl(
                      mode: _mode,
                      onSelect: (mode) => setState(() => _mode = mode),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _CircleButton(
                    icon: Icons.chevron_left,
                    tooltip: 'Previous',
                    onTap: () => _move(-1),
                  ),
                  const SizedBox(width: 4),
                  _CircleButton(
                    icon: Icons.chevron_right,
                    tooltip: 'Next',
                    onTap: () => _move(1),
                  ),
                  // The design's Today pill sits with the day controls;
                  // Month/Week keep chevrons only.
                  if (_mode == _Mode.day) ...[
                    const SizedBox(width: 8),
                    _TintPill(
                      label: 'Today',
                      textColor: tintText,
                      onTap: () => _select(dateOnly(DateTime.now())),
                    ),
                  ],
                ],
              ),
              if (unscheduled.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _TintPill(
                      label: 'Unscheduled ${unscheduled.length}',
                      textColor: tintText,
                      onTap: () => _showUnscheduled(unscheduled),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          // Swipe sideways to move, as in other calendars.
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              final speed = details.primaryVelocity ?? 0;
              if (speed.abs() > 250) _move(speed < 0 ? 1 : -1);
            },
            child: switch (_mode) {
              _Mode.month => MonthView(
                selected: _selected,
                tasks: tasks,
                onSelect: _select,
                onOpen: open,
                onAdd: () =>
                    openTaskEditor(context, initialDueDate: dateKey(_selected)),
              ),
              _Mode.week => WeekView(
                selected: _selected,
                tasks: tasks,
                onOpen: open,
                onOpenDay: (date) => setState(() {
                  _selected = date;
                  _mode = _Mode.day;
                }),
              ),
              _Mode.day => DayView(
                key: ValueKey(dateKey(_selected)),
                selected: _selected,
                tasks: tasks,
                onOpen: open,
                onAddAt: (time) =>
                    openTaskEditor(context, initialScheduledAt: time),
              ),
            },
          ),
        ),
      ],
    );
  }
}

/// Month / Week / Day pill track. Selected segment is the primary fill.
class _SegmentedControl extends StatelessWidget {
  const _SegmentedControl({required this.mode, required this.onSelect});

  final _Mode mode;
  final ValueChanged<_Mode> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = theme.brightness == Brightness.dark
        ? _trackDark
        : _trackLight;
    const labels = {_Mode.month: 'Month', _Mode.week: 'Week', _Mode.day: 'Day'};
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final m in _Mode.values) ...[
            if (m != _Mode.month) const SizedBox(width: 4),
            Expanded(
              child: _Segment(
                label: labels[m]!,
                selected: m == mode,
                onTap: () => onSelect(m),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small circular previous/next button (32px, as in the design frames).
class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: CircleBorder(side: BorderSide(color: scheme.outline)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 17, color: scheme.onSurface),
          ),
        ),
      ),
    );
  }
}

/// Tint pill used for "Today" and the unscheduled-tasks shortcut.
class _TintPill extends StatelessWidget {
  const _TintPill({
    required this.label,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
