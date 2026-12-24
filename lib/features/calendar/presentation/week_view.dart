import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_filters.dart';
import 'event_block.dart';

/// One row per day with full-width tasks, like a calendar's schedule view.
/// Seven narrow columns would not leave room for titles on a phone.
class WeekView extends StatelessWidget {
  const WeekView({
    super.key,
    required this.selected,
    required this.tasks,
    required this.onOpenDay,
    required this.onOpen,
  });

  final DateTime selected;
  final List<Task> tasks;
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<Task> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final monday = startOfWeek(selected);

    Widget row(DateTime date) {
      final key = dateKey(date);
      final isToday = key == dateKey(DateTime.now());
      // Timed tasks in order, after the all-day ones.
      final onDay = tasks.where((t) => t.isOn(key)).toList()
        ..sort((a, b) => _time(a, key).compareTo(_time(b, key)));

      return Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => onOpenDay(date),
              child: SizedBox(
                width: 56,
                child: Column(
                  children: [
                    Text(
                      DateFormat('EEE').format(date),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: isToday
                          ? scheme.primary
                          : Colors.transparent,
                      foregroundColor: isToday
                          ? scheme.onPrimary
                          : scheme.onSurface,
                      child: Text(
                        '${date.day}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final t in onDay)
                    EventBlock(
                      t,
                      showTime: t.scheduledDay == key,
                      onTap: () => onOpen(t),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [for (var i = 0; i < 7; i++) row(addDays(monday, i))],
    );
  }

  String _time(Task t, String day) =>
      t.scheduledDay == day ? DateFormat('HH:mm').format(t.scheduledAt!) : '';
}
