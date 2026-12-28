import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_filters.dart';
import 'event_block.dart';

const _hourHeight = 56.0;

/// Height of the inserted now-line row, excluding the proportional
/// top offset within the current hour.
const _nowRowHeight = 18.0;

/// Burnt-orange accent from the design (light / derived dark).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);

/// Tinted-pill text (light / derived dark).
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);

/// Height the inserted now row adds before its hour row: the line sits
/// at the current minute's proportion of the hour.
double _nowInsertHeight(DateTime now) =>
    _nowRowHeight + (now.minute / 60) * _hourHeight;

/// Due-only tasks ("Any time today") and unscheduled tasks sit above
/// the hour timeline, as before: the timeline keeps its own scroll
/// position (auto-scrolled to the first timed task, or 7am), so the
/// sections above it are not part of that scroll math.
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
    final now = DateTime.now();
    final day = dateKey(widget.selected);
    final hours = widget.tasks
        .where((t) => t.scheduledDay == day)
        .map((t) => t.scheduledAt!.hour);
    final first = hours.isEmpty ? 7 : hours.reduce((a, b) => a < b ? a : b);
    var offset = first * _hourHeight;
    // The inserted now row sits above the current hour; account for it
    // when it pushes the first timed hour down.
    if (day == dateKey(now) && now.hour <= first) {
      offset += _nowInsertHeight(now);
    }
    _scroll = ScrollController(initialScrollOffset: offset);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final tintText = dark ? _tintTextDark : _tintTextLight;
    final now = DateTime.now();
    final selected = widget.selected;
    final day = dateKey(selected);
    final isToday = day == dateKey(now);
    final timed = widget.tasks.where((t) => t.scheduledDay == day).toList()
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    final allDay = widget.tasks
        .where((t) => t.dueDate == day && t.scheduledDay != day)
        .toList();
    final unscheduled = widget.tasks
        .where((t) => t.isUnscheduled && !t.isDone)
        .toList();
    final line = BorderSide(color: scheme.outline.withValues(alpha: 0.5));

    Widget gutter(String text, {Color? color, FontWeight? weight}) => SizedBox(
      width: 60,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(
          text,
          textAlign: TextAlign.right,
          maxLines: 1,
          style: TextStyle(
            fontSize: 11,
            fontWeight: weight ?? FontWeight.w500,
            color: color ?? scheme.onSurface,
          ),
        ),
      ),
    );

    Widget sectionLabel(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    /// A capped, independently scrolling list above the timeline.
    Widget taskSection(List<Task> section) => ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 200),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Column(
          children: [
            for (var i = 0; i < section.length; i++)
              EventBlock(
                section[i],
                index: i,
                onTap: () => widget.onOpen(section[i]),
              ),
          ],
        ),
      ),
    );

    /// Now indicator for today: an orange line at the current minute's
    /// proportion of the current hour, inserted as its own row inside
    /// the timeline scroll content so it tracks real hour heights even
    /// when an hour row overflows past 56px.
    Widget nowRow() => Column(
      children: [
        SizedBox(height: (now.minute / 60) * _hourHeight),
        Row(
          children: [
            gutter(
              DateFormat('h:mm a').format(now),
              color: accent,
              weight: FontWeight.w700,
            ),
            Expanded(
              child: Container(
                height: 2,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'NOW',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: tintText,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    return Column(
      children: [
        if (allDay.isNotEmpty) ...[
          sectionLabel('Any time today'),
          taskSection(allDay),
        ],
        if (unscheduled.isNotEmpty) ...[
          sectionLabel('Unscheduled'),
          taskSection(unscheduled),
        ],
        sectionLabel('Scheduled'),
        if (timed.isEmpty && allDay.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'No tasks on this date.',
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.only(bottom: 96),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (var hour = 0; hour < 24; hour++) ...[
                    if (isToday && hour == now.hour) nowRow(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        gutter(
                          DateFormat('h:mm a').format(
                            DateTime(
                              selected.year,
                              selected.month,
                              selected.day,
                              hour,
                            ),
                          ),
                        ),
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
                              padding: const EdgeInsets.fromLTRB(0, 3, 0, 0),
                              decoration: BoxDecoration(
                                border: Border(top: line),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (var i = 0; i < timed.length; i++)
                                    if (timed[i].scheduledAt!.hour == hour)
                                      EventBlock(
                                        timed[i],
                                        showTime: true,
                                        index: i,
                                        compact: true,
                                        onTap: () => widget.onOpen(timed[i]),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
