import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../tasks/domain/task_enums.dart';
import '../../tasks/domain/task_filters.dart';

/// Background and text colour for a task, by priority.
(Color, Color) eventColors(BuildContext context, Task task) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  final base = switch (task.priority) {
    TaskPriority.high => const Color(0xFFD93025),
    TaskPriority.normal => const Color(0xFF1A73E8),
    TaskPriority.low => const Color(0xFF5F6368),
  };
  if (task.isDone) {
    return (base.withValues(alpha: 0.18), scheme.onSurfaceVariant);
  }
  // Lighten in dark mode so the block does not glare.
  return (dark ? Color.lerp(base, Colors.black, 0.2)! : base, Colors.white);
}

/// A solid block like a calendar event, with the full title readable.
class EventBlock extends StatelessWidget {
  const EventBlock(
    this.task, {
    super.key,
    required this.onTap,
    this.showTime = false,
  });

  final Task task;
  final VoidCallback onTap;
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = eventColors(context, task);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                    decoration: task.isDone ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (showTime && task.scheduledAt != null)
                  Text(
                    DateFormat('HH:mm').format(task.scheduledAt!),
                    style: TextStyle(color: foreground, fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
