import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_filters.dart';
import 'event_block.dart';

const _hourHeight = 56.0;

/// All-day tasks on top, then an hour-by-hour timeline.
class DayView extends StatefulWidget {
  const DayView({
    super.key,
    required this.selected,
    required this.tasks,
    required this.onOpen,
    required this.onAddAt,
  });

  final DateTime selected;
  final List<Task> tasks;
  final ValueChanged<Task> onOpen;

  /// Called when an empty hour is tapped.
  final ValueChanged<DateTime> onAddAt;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    // Open at the first timed task, or at the start of a normal day.
    final day = dateKey(widget.selected);
    final hours = widget.tasks
        .where((t) => t.scheduledDay == day)
        .map((t) => t.scheduledAt!.hour);
    final first = hours.isEmpty ? 7 : hours.reduce((a, b) => a < b ? a : b);
    _scroll = ScrollController(initialScrollOffset: first * _hourHeight);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final day = dateKey(selected);
    final timed = widget.tasks.where((t) => t.scheduledDay == day).toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    final allDay = widget.tasks
        .where((t) => t.dueDate == day && t.scheduledDay != day)
        .toList();
    final line = BorderSide(color: scheme.outline.withValues(alpha: 0.5));

    Widget gutter(String text) => SizedBox(
      width: 56,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall,
      ),
    );

    return Column(
      children: [
        if (allDay.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 4, 12, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  gutter('All day'),
                  Expanded(
                    child: Column(
                      children: [
                        for (final t in allDay)
                          EventBlock(t, onTap: () => widget.onOpen(t)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 96),
            child: Column(
              children: [
                for (var hour = 0; hour < 24; hour++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      gutter('${hour.toString().padLeft(2, '0')}:00'),
                      Expanded(
                        child: InkWell(
                          onTap: () => widget.onAddAt(
                            DateTime(
                              selected.year,
                              selected.month,
                              selected.day,
                              hour,
                            ),
                          ),
                          child: Container(
                            constraints: const BoxConstraints(
                              minHeight: _hourHeight,
                            ),
                            padding: const EdgeInsets.fromLTRB(4, 3, 12, 0),
                            decoration: BoxDecoration(
                              border: Border(top: line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final t in timed.where(
                                  (t) => t.scheduledAt!.hour == hour,
                                ))
                                  EventBlock(
                                    t,
                                    showTime: true,
                                    onTap: () => widget.onOpen(t),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
