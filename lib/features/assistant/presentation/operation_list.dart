import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../tasks/application/task_providers.dart';
import '../domain/proposal.dart';

/// Plain-language preview of each change, shown before anything is saved.
class OperationList extends ConsumerWidget {
  const OperationList(this.operations, {super.key});

  final List<Operation> operations;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titles = {
      for (final t in ref.watch(tasksProvider).value ?? const []) t.id: t.title,
    };
    String name(String id) => titles[id] ?? 'unknown task';

    String details(TaskChanges c) => [
      if (c.status != null) 'status ${c.status!.name}',
      if (c.priority != null) '${c.priority!.name} priority',
      if (c.category != null) 'category ${c.category}',
      if (c.dueDate != null) 'due ${c.dueDate}',
      if (c.scheduledAt != null)
        'at ${DateFormat('d MMM HH:mm').format(c.scheduledAt!)}',
      if (c.description != null) 'description: ${c.description}',
    ].join(', ');

    String describe(Operation op) => switch (op) {
      CreateTask(:final task) => [
        'Create: ${task.title ?? '(no title)'}',
        details(task),
      ].where((s) => s.isNotEmpty).join('\n'),
      UpdateTask(:final taskId, :final changes) => [
        'Update: ${name(taskId)}',
        if (changes.title != null) 'rename to ${changes.title}',
        details(changes),
      ].where((s) => s.isNotEmpty).join('\n'),
      CompleteTask(:final taskId) => 'Complete: ${name(taskId)}',
      DeleteTask(:final taskId) => 'Delete: ${name(taskId)}',
      DeleteAllTasks() => 'Delete ALL tasks (${titles.length})',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final op in operations)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(describe(op)),
            ),
          ),
      ],
    );
  }
}
