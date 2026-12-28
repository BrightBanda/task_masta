import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../tasks/domain/task_enums.dart';
import '../../tasks/domain/task_filters.dart';

/// Burnt-orange accent from the design (light / derived dark).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);

/// A tonal task card, as in the calendar design frames.
///
/// The whole card opens the editor; the overflow glyph is a visual
/// affordance only (it is not a separate button). The left bar encodes
/// state: done or high priority -> accent, overdue -> danger, otherwise
/// ink. Red stays reserved for overdue.
class EventBlock extends StatelessWidget {
  const EventBlock(
    this.task, {
    super.key,
    required this.onTap,
    this.showTime = false,
    this.index = 0,
    this.compact = false,
  });

  final Task task;
  final VoidCallback onTap;

  /// Prefix the meta line with the scheduled start time, when known.
  final bool showTime;

  /// Position in the visible list, used only for the entrance stagger.
  final int index;

  /// Tighter radius for timeline rows (16px instead of 18px).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final todayKey = dateKey(DateTime.now());
    final overdue =
        !task.isDone &&
        task.primaryDay != null &&
        task.primaryDay!.compareTo(todayKey) < 0;
    final barColor = task.isDone
        ? accent
        : overdue
        ? scheme.error
        : task.priority == TaskPriority.high
        ? accent
        : scheme.onSurface;
    final radius = BorderRadius.circular(compact ? 16 : 18);

    final parts = <String>[];
    if (overdue) parts.add('Due date passed');
    if (showTime && task.scheduledAt != null) {
      parts.add(DateFormat('h:mm a').format(task.scheduledAt!));
    }
    final category = task.category?.trim();
    if (category != null && category.isNotEmpty) parts.add(category);
    if (parts.isEmpty && task.scheduledAt == null && task.dueDate != null) {
      parts.add('All day');
    }
    final meta = parts.join(' · ');

    final card = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: radius,
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 4,
                      height: 36,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                              color: task.isDone
                                  ? scheme.onSurfaceVariant
                                  : scheme.onSurface,
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (meta.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: overdue
                                    ? scheme.error
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.more_horiz,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Light stagger fade+rise on entrance, as on the Tasks screen.
    // Reduced motion skips it.
    if (MediaQuery.of(context).disableAnimations) return card;
    final delayMs = (index.clamp(0, 6) * 40).toInt();
    const fadeMs = 180;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: delayMs + fadeMs),
      builder: (context, value, child) {
        final local = ((value * (delayMs + fadeMs) - delayMs) / fadeMs).clamp(
          0.0,
          1.0,
        );
        final eased = Curves.easeOut.transform(local);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - eased)),
            child: child,
          ),
        );
      },
      child: card,
    );
  }
}
