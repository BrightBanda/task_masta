import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_enums.dart';
import '../domain/task_filters.dart';
import 'task_editor.dart';

/// Burnt-orange accent from the design (light / derived dark).
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _tintTextLight = Color(0xFF7C3E0E);
const _tintTextDark = Color(0xFFE8B07D);
const _dangerTintLight = Color(0xFFFDECEA);
const _dangerTintDark = Color(0xFF3A2422);

class TaskCard extends ConsumerWidget {
  const TaskCard(this.task, {super.key, this.index = 0});

  final Task task;

  /// Position in the visible list, used only for the entrance stagger.
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final repository = ref.read(taskRepositoryProvider);
    void toggle() => repository.setCompleted(task.id, !task.isDone);

    final now = DateTime.now();
    final todayKey = dateKey(now);
    final overdue =
        !task.isDone &&
        task.primaryDay != null &&
        task.primaryDay!.compareTo(todayKey) < 0;

    final barColor = task.isDone
        ? accent
        : overdue
        ? scheme.error
        : scheme.onSurface;

    final surface = Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => openTaskEditor(context, task: task),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4,
                    height: 40,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _AnimatedCheckbox(
                    checked: task.isDone,
                    accent: accent,
                    stroke: scheme.onSurface,
                    uncheckedFill: dark
                        ? scheme.surfaceContainerLow
                        : Colors.white,
                    onTap: toggle,
                  ),
                  const SizedBox(width: 6),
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
                        const SizedBox(height: 3),
                        Text(
                          _metaLine(task, now, overdue),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        if (_hasPills(task, overdue)) ...[
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (task.category != null)
                                Pill(
                                  task.category!,
                                  backgroundColor: scheme.surface,
                                  foregroundColor: scheme.onSurfaceVariant,
                                ),
                              if (task.priority == TaskPriority.high)
                                Pill(
                                  'High priority',
                                  backgroundColor: scheme.secondaryContainer,
                                  foregroundColor: dark
                                      ? _tintTextDark
                                      : _tintTextLight,
                                ),
                              if (overdue)
                                Pill(
                                  'Overdue',
                                  backgroundColor: dark
                                      ? _dangerTintDark
                                      : _dangerTintLight,
                                  foregroundColor: scheme.error,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    tooltip: 'Task actions',
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.more_horiz,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    color: scheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          openTaskEditor(context, task: task);
                        case 'toggle':
                          toggle();
                        case 'delete':
                          deleteTask(context, ref, task);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'toggle',
                        child: Row(
                          children: [
                            Icon(
                              task.isDone ? Icons.undo : Icons.check,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(task.isDone ? 'Reopen' : 'Complete'),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: scheme.error,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Delete',
                              style: TextStyle(color: scheme.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    final card = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Dismissible(
        key: ValueKey('swipe-${task.id}'),
        // Done tasks are reopened with the checkbox, not by a stray swipe.
        direction: task.isDone
            ? DismissDirection.none
            : DismissDirection.horizontal,
        // Completing keeps the task, so the card slides back. Tabs that hide
        // done tasks drop it when the list updates.
        confirmDismiss: (_) async {
          await repository.setCompleted(task.id, true);
          return false;
        },
        background: _SwipeBackground(accent, Alignment.centerLeft),
        secondaryBackground: _SwipeBackground(accent, Alignment.centerRight),
        child: surface,
      ),
    );

    // Light stagger fade+rise on entrance. Reduced motion skips it.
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

  bool _hasPills(Task task, bool overdue) =>
      task.category != null || task.priority == TaskPriority.high || overdue;

  /// One-line meta composed from the real date/time fields, e.g.
  /// "Today · 9:00 AM", "Overdue · Tue 16 Dec", "Tomorrow", "Done today".
  String _metaLine(Task task, DateTime now, bool overdue) {
    final parts = <String>[];
    if (task.isDone) {
      if (task.primaryDay != null) {
        parts.add(
          task.primaryDay == dateKey(now)
              ? 'Done today'
              : 'Done · ${relativeDay(task.primaryDay!, now)}',
        );
      } else {
        parts.add('Done');
      }
    } else if (overdue) {
      parts.add(
        'Overdue · ${DateFormat('EEE d MMM').format(parseDateKey(task.primaryDay!))}',
      );
    } else if (task.primaryDay != null) {
      parts.add(relativeDay(task.primaryDay!, now));
    }
    if (task.scheduledAt != null) {
      parts.add(DateFormat('h:mm a').format(task.scheduledAt!));
    }
    if (parts.isEmpty) {
      final description = task.description?.trim();
      if (description != null && description.isNotEmpty) return description;
      return '';
    }
    return parts.join(' · ');
  }
}

/// Shown behind a card while it is swiped.
class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground(this.color, this.alignment);

  final Color color;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Container(
    alignment: alignment,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Icon(Icons.check, color: Colors.white),
  );
}

/// Circular checkbox whose checkmark scales/fades in on toggle.
///
/// Native animation for now; the Lottie completion asset
/// (`task_completion.json`) is wired up in a separate later phase.
class _AnimatedCheckbox extends StatelessWidget {
  const _AnimatedCheckbox({
    required this.checked,
    required this.accent,
    required this.stroke,
    required this.uncheckedFill,
    required this.onTap,
  });

  final bool checked;
  final Color accent;
  final Color stroke;
  final Color uncheckedFill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return Semantics(
      button: true,
      checked: checked,
      label: checked ? 'Reopen task' : 'Complete task',
      child: Tooltip(
        message: checked ? 'Reopen task' : 'Complete task',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: checked ? 1 : 0),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                builder: (context, value, _) {
                  final fill = Color.lerp(uncheckedFill, accent, value);
                  final ring = Color.lerp(stroke, accent, value);
                  return Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                      border: Border.all(color: ring!, width: 1.5),
                    ),
                    child: value > 0.05
                        ? Opacity(
                            opacity: value.clamp(0.0, 1.0),
                            child: Transform.scale(
                              scale: 0.6 + 0.4 * value,
                              child: const Icon(
                                Icons.check,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
