import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_filters.dart';
import '../../tasks/presentation/task_editor.dart';
import 'day_view.dart';
import 'month_view.dart';
import 'week_view.dart';

enum _Mode { month, week, day }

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

  String get _heading => switch (_mode) {
    _Mode.month || _Mode.week => DateFormat('MMMM yyyy').format(_selected),
    _Mode.day => DateFormat('EEE, d MMM').format(_selected),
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
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final unscheduled = tasks
        .where((t) => t.isUnscheduled && !t.isDone)
        .toList();
    void open(Task t) => openTaskEditor(context, task: t);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _heading,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: () => _select(dateOnly(DateTime.now())),
                child: const Text('Today'),
              ),
              IconButton(
                tooltip: 'Previous',
                onPressed: () => _move(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next',
                onPressed: () => _move(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Row(
            children: [
              for (final mode in _Mode.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      '${mode.name[0].toUpperCase()}${mode.name.substring(1)}',
                    ),
                    selected: mode == _mode,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _mode = mode),
                  ),
                ),
              const Spacer(),
              if (unscheduled.isNotEmpty)
                TextButton(
                  onPressed: () => _showUnscheduled(unscheduled),
                  child: Text('Unscheduled ${unscheduled.length}'),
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
