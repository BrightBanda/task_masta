import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_filters.dart';
import 'event_block.dart';

/// A clean grid with task bars, and the selected day's tasks underneath.
class MonthView extends StatelessWidget {
  const MonthView({
    super.key,
    required this.selected,
    required this.tasks,
    required this.onSelect,
    required this.onOpen,
    required this.onAdd,
  });

  final DateTime selected;
  final List<Task> tasks;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<Task> onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(selected.year, selected.month);
    final start = startOfWeek(first);
    final days = DateTime(selected.year, selected.month + 1, 0).day;
    final weeks = ((first.weekday - 1 + days) / 7).ceil();
    final onDay = tasks.where((t) => t.isOn(dateKey(selected))).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Row(
          children: [
            for (final name in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var week = 0; week < weeks; week++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(child: _cell(context, addDays(start, week * 7 + i))),
            ],
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('EEEE, d MMMM').format(selected),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              for (final t in onDay)
                EventBlock(t, showTime: true, onTap: () => onOpen(t)),
              if (onDay.isEmpty) const Text('Nothing on this day.'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final scheme = Theme.of(context).colorScheme;
    final key = dateKey(date);
    final onDay = tasks.where((t) => t.isOn(key)).toList();
    final isSelected = key == dateKey(selected);
    final isToday = key == dateKey(DateTime.now());
    final inMonth = date.month == selected.month;

    return InkWell(
      onTap: () => onSelect(date),
      child: Semantics(
        selected: isSelected,
        child: Container(
          // Room for two bars and "+N", which grows with the font size.
          height: 58 + MediaQuery.textScalerOf(context).scale(16),
          padding: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: isSelected ? scheme.surfaceContainerHighest : null,
            border: Border(
              top: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.symmetric(vertical: 2),
                alignment: Alignment.center,
                decoration: isToday
                    ? BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      )
                    : null,
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isToday
                        ? scheme.onPrimary
                        : inMonth
                        ? scheme.onSurface
                        : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
              ),
              for (final t in onDay.take(2)) _bar(context, t),
              if (onDay.length > 2)
                Text(
                  '+${onDay.length - 2}',
                  style: TextStyle(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, Task task) {
    final (background, foreground) = eventColors(context, task);
    return Container(
      width: double.infinity,
      height: 13,
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        task.title,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: TextStyle(fontSize: 9, height: 1.35, color: foreground),
      ),
    );
  }
}
