import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/domain/task_filters.dart';
import '../../tasks/presentation/task_editor.dart';

enum _Mode { month, week, day }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  var _mode = _Mode.month;
  var _selected = dateOnly(DateTime.now());

  void _move(int step) => setState(() {
    _selected = switch (_mode) {
      _Mode.month => DateTime(_selected.year, _selected.month + step, 1),
      _Mode.week => addDays(_selected, 7 * step),
      _Mode.day => addDays(_selected, step),
    };
  });

  String get _heading => switch (_mode) {
    _Mode.month => DateFormat('MMMM yyyy').format(_selected),
    _Mode.week =>
      '${DateFormat('d MMM').format(startOfWeek(_selected))} – '
          '${DateFormat('d MMM').format(addDays(startOfWeek(_selected), 6))}',
    _Mode.day => DateFormat('EEEE, d MMMM').format(_selected),
  };

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider).value ?? const <Task>[];
    final day = dateKey(_selected);
    final onDay = tasks.where((t) => t.isOn(day)).toList();
    final unscheduled = tasks
        .where((t) => t.isUnscheduled && !t.isDone)
        .toList();

    Widget nav(Widget child, VoidCallback onPressed) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: OutlinedButton(onPressed: onPressed, child: child),
      ),
    );

    return ListView(
      padding: pagePadding,
      children: [
        ScreenHeader(_heading, 'See when tasks are scheduled.'),
        Row(
          children: [
            nav(
              const Icon(Icons.chevron_left, semanticLabel: 'Previous'),
              () => _move(-1),
            ),
            nav(
              const Text('Today'),
              () => setState(() => _selected = dateOnly(DateTime.now())),
            ),
            nav(
              const Icon(Icons.chevron_right, semanticLabel: 'Next'),
              () => _move(1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<_Mode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: _Mode.month, label: Text('Month')),
            ButtonSegment(value: _Mode.week, label: Text('Week')),
            ButtonSegment(value: _Mode.day, label: Text('Day')),
          ],
          selected: {_mode},
          onSelectionChanged: (s) => setState(() => _mode = s.first),
        ),
        const SizedBox(height: 12),
        if (_mode == _Mode.month) _monthGrid(tasks),
        if (_mode == _Mode.week) _weekStrip(tasks),
        const SizedBox(height: 12),
        if (onDay.isEmpty)
          const Text('No tasks on this date.')
        else
          for (final t in onDay) _row(t),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => openTaskEditor(context, initialDueDate: day),
          child: Text(
            '+ Add task on ${DateFormat('EEE, d MMM').format(_selected)}',
          ),
        ),
        if (unscheduled.isNotEmpty) ...[
          const Divider(height: 32),
          Text(
            'Unscheduled tasks',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          for (final t in unscheduled) _row(t),
        ],
      ],
    );
  }

  Widget _row(Task task) {
    final time = task.scheduledAt;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        title: Text(
          task.title,
          style: task.isDone
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        // Scheduled time and due date are shown separately.
        subtitle: Text(
          [
            if (time != null)
              'Scheduled ${DateFormat('d MMM, HH:mm').format(time)}',
            if (task.dueDate != null) 'Due ${task.dueDate}',
          ].join(' · '),
        ),
        onTap: () => openTaskEditor(context, task: task),
      ),
    );
  }

  Widget _cell(DateTime date, List<Task> tasks, {bool showWeekday = false}) {
    final scheme = Theme.of(context).colorScheme;
    final key = dateKey(date);
    final onDay = tasks.where((t) => t.isOn(key)).toList();
    final selected = key == dateKey(_selected);
    final today = key == dateKey(DateTime.now());

    return Padding(
      padding: const EdgeInsets.all(1),
      child: InkWell(
        onTap: () => setState(() => _selected = date),
        child: Semantics(
          selected: selected,
          child: Container(
            height: showWeekday ? 72 : 52,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: selected ? scheme.surfaceContainerHighest : null,
              border: Border.all(
                color: selected ? scheme.primary : scheme.outline,
              ),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showWeekday)
                  Text(
                    DateFormat('EEE').format(date),
                    style: const TextStyle(fontSize: 11),
                  ),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: today ? FontWeight.w900 : FontWeight.w500,
                    decoration: today ? TextDecoration.underline : null,
                  ),
                ),
                if (onDay.isNotEmpty)
                  Text(
                    onDay.length == 1
                        ? onDay.first.title
                        : '${onDay.length} tasks',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _monthGrid(List<Task> tasks) {
    final first = DateTime(_selected.year, _selected.month);
    final count = DateTime(_selected.year, _selected.month + 1, 0).day;
    final cells = <Widget>[
      for (var i = 1; i < first.weekday; i++) const SizedBox.shrink(),
      for (var d = 0; d < count; d++) _cell(addDays(first, d), tasks),
    ];
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }

    return Column(
      children: [
        Row(
          children: [
            for (final name in [
              'Mon',
              'Tue',
              'Wed',
              'Thu',
              'Fri',
              'Sat',
              'Sun',
            ])
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < cells.length; i += 7)
          Row(
            children: [
              for (final cell in cells.sublist(i, i + 7)) Expanded(child: cell),
            ],
          ),
      ],
    );
  }

  Widget _weekStrip(List<Task> tasks) => Row(
    children: [
      for (var i = 0; i < 7; i++)
        Expanded(
          child: _cell(
            addDays(startOfWeek(_selected), i),
            tasks,
            showWeekday: true,
          ),
        ),
    ],
  );
}
