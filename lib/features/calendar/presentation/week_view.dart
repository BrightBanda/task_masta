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

/// Week strip on top (tap a day to open it in Day mode), then the
/// existing per-day rows with that day's tasks, as before.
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
    final selectedKey = dateKey(selected);
    final todayKey = dateKey(DateTime.now());

    Widget row(DateTime date) {
      final key = dateKey(date);
      final isToday = key == todayKey;
      final isSelected = key == selectedKey;
      // Timed tasks in order, after the all-day ones.
      final onDay = tasks.where((t) => t.isOn(key)).toList()
        ..sort((a, b) => _time(a, key).compareTo(_time(b, key)));

      return Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 10),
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
                width: 52,
                child: Column(
                  children: [
                    Text(
                      DateFormat('EEE').format(date),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected ? scheme.primary : Colors.transparent,
                        shape: BoxShape.circle,
                        border: isToday && !isSelected
                            ? Border.all(
                                color: scheme.brightness == Brightness.dark
                                    ? _accentDark
                                    : _accentLight,
                              )
                            : null,
                      ),
                      child: Text(
                        '${date.day}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: isSelected || isToday
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? scheme.onPrimary
                              : isToday
                              ? (scheme.brightness == Brightness.dark
                                    ? _accentDark
                                    : _accentLight)
                              : scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < onDay.length; i++)
                    EventBlock(
                      onDay[i],
                      showTime: onDay[i].scheduledDay == key,
                      index: i,
                      compact: true,
                      onTap: () => onOpen(onDay[i]),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _stripCell(context, addDays(monday, i))),
            ],
          ],
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < 7; i++) row(addDays(monday, i)),
      ],
    );
  }

  Widget _stripCell(BuildContext context, DateTime date) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final key = dateKey(date);
    final isSelected = key == dateKey(selected);
    final isToday = key == dateKey(DateTime.now());
    final count = tasks.where((t) => t.isOn(key)).length;
    // One dot for a day with tasks, two for several; today keeps a
    // single accent dot even when it has no tasks.
    final dotCount = count == 0 ? (isToday ? 1 : 0) : (count > 1 ? 2 : 1);

    return Semantics(
      selected: isSelected,
      button: true,
      label: DateFormat('EEEE, d MMMM').format(date),
      child: Container(
        height: 62,
        decoration: BoxDecoration(
          color: isSelected ? scheme.primary : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => onOpenDay(date),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('EEE').format(date),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? (dark
                                ? scheme.onPrimary.withValues(alpha: 0.7)
                                : const Color(0xFFFBEEDD))
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? scheme.onPrimary
                          : isToday
                          ? accent
                          : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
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
    );
  }

  String _time(Task t, String day) =>
      t.scheduledDay == day ? DateFormat('HH:mm').format(t.scheduledAt!) : '';
}
