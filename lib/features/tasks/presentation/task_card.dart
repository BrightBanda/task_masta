import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_enums.dart';
import '../domain/task_filters.dart';
import 'task_editor.dart';

class TaskCard extends ConsumerWidget {
  const TaskCard(this.task, {super.key});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final repository = ref.read(taskRepositoryProvider);
    void toggle() => repository.setCompleted(task.id, !task.isDone);

    Widget action(IconData icon, String label, VoidCallback onPressed) =>
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Tooltip(
              message: label,
              child: OutlinedButton(
                onPressed: onPressed,
                child: Icon(icon, size: 18),
              ),
            ),
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Checkbox(value: task.isDone, onChanged: (_) => toggle()),
                Expanded(
                  child: InkWell(
                    onTap: () => openTaskEditor(context, task: task),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: task.isDone
                                  ? scheme.onSurfaceVariant
                                  : null,
                              decoration: task.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          if (task.description != null)
                            Text(
                              task.description!,
                              style: TextStyle(color: scheme.onSurfaceVariant),
                            ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (task.dueDate != null)
                                Pill(
                                  relativeDay(task.dueDate!, DateTime.now()),
                                  color:
                                      !task.isDone &&
                                          task.dueDate!.compareTo(
                                                dateKey(DateTime.now()),
                                              ) <=
                                              0
                                      ? scheme.error
                                      : null,
                                ),
                              Pill(
                                task.priority.name,
                                color: task.priority == TaskPriority.high
                                    ? scheme.error
                                    : null,
                              ),
                              if (task.category != null) Pill(task.category!),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            Row(
              children: [
                action(
                  Icons.edit_outlined,
                  'Edit',
                  () => openTaskEditor(context, task: task),
                ),
                action(
                  task.isDone ? Icons.undo : Icons.check,
                  task.isDone ? 'Reopen' : 'Complete',
                  toggle,
                ),
                action(
                  Icons.delete_outline,
                  'Delete',
                  () => deleteTask(context, ref, task),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
