import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_filters.dart';
import 'event_block.dart';

/// Burnt-orange accent from the design (light / derived dark).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);

/// Dot colour on the selected (black) cell, from the design frames.
const _selectedDot = Color(0xFFF0A04B);

/// Tonal month grid with task dots, and the selected day's tasks below.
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
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(selected.year, selected.month);
    final start = startOfWeek(first);
    final days = DateTime(selected.year, selected.month + 1, 0).day;
    final weeks = ((first.weekday - 1 + days) / 7).ceil();
    final onDay = tasks.where((t) => t.isOn(dateKey(selected))).toList();
    final isToday = dateKey(selected) == dateKey(DateTime.now());

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        Row(
          children: [
            for (final name in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var week = 0; week < weeks; week++)
          Padding(
            padding: EdgeInsets.only(bottom: week == weeks - 1 ? 0 : 4),
            child: Row(
              children: [
                for (var i = 0; i < 7; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(child: _cell(context, addDays(start, week * 7 + i))),
                ],
              ],
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('EEEE, d MMMM').format(selected),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (isToday)
              Text(
                'Today',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < onDay.length; i++)
          EventBlock(
            onDay[i],
            showTime: true,
            index: i,
            onTap: () => onOpen(onDay[i]),
          ),
        if (onDay.isEmpty)
          Text(
            'No tasks on this date.',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        const SizedBox(height: 12),
        Material(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(999),
          child: InkWell(
            onTap: onAdd,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add, size: 16, color: scheme.onPrimary),
                  const SizedBox(width: 6),
                  Text(
                    'Add task on ${DateFormat('EEE, d MMM').format(selected)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: scheme.onPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = theme.brightness == Brightness.dark
        ? _accentDark
        : _accentLight;
    final key = dateKey(date);
    final count = tasks.where((t) => t.isOn(key)).length;
    final isSelected = key == dateKey(selected);
    final isToday = key == dateKey(DateTime.now());
    final inMonth = date.month == selected.month;
    // One dot for a day with tasks, two for several; today keeps a
    // single accent dot even when it has no tasks.
    final dotCount = count == 0 ? (isToday ? 1 : 0) : (count > 1 ? 2 : 1);
    final background = isSelected
        ? scheme.primary
        : inMonth
        ? scheme.surfaceContainerLow
        : Colors.transparent;
    final numberColor = isSelected
        ? scheme.onPrimary
        : isToday
        ? accent
        : inMonth
        ? scheme.onSurface
        : scheme.onSurfaceVariant.withValues(alpha: 0.55);

    return Semantics(
      selected: isSelected,
      child: Container(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onSelect(date),
              child: SizedBox(
                height: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${date.day}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : isToday
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: numberColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    SizedBox(
                      height: 5,
                      child: dotCount > 0
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var d = 0; d < dotCount; d++) ...[
                                  if (d > 0) const SizedBox(width: 3),
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: isSelected ? _selectedDot : accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ],
                            )
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
