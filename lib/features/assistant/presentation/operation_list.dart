import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../tasks/application/task_providers.dart';
import '../domain/proposal.dart';

/// Burnt-orange accent / danger tint from the design (light / derived dark),
/// matching tasks_screen.dart / task_card.dart.
const _accentLight = Color(0xFF9E5013);
const _accentDark = Color(0xFFD98A4A);
const _dangerTintLight = Color(0xFFFDECEA);
const _dangerTintDark = Color(0xFF3A2422);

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

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final accent = dark ? _accentDark : _accentLight;
    final dangerTint = dark ? _dangerTintDark : _dangerTintLight;

    ({IconData icon, bool danger}) glyph(Operation op) => switch (op) {
      CreateTask() => (icon: Icons.add, danger: false),
      CompleteTask() => (icon: Icons.check, danger: false),
      UpdateTask() => (icon: Icons.edit_outlined, danger: false),
      DeleteTask() => (icon: Icons.delete_outline, danger: true),
      DeleteAllTasks() => (icon: Icons.delete_outline, danger: true),
    };

    final rows = <Widget>[];
    for (var i = 0; i < operations.length; i++) {
      final op = operations[i];
      final g = glyph(op);
      if (i > 0) rows.add(const SizedBox(height: 8));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: g.danger ? dangerTint : scheme.surfaceContainerLow,
                shape: BoxShape.circle,
              ),
              child: Icon(
                g.icon,
                size: 13,
                color: g.danger ? scheme.error : accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                describe(op),
                style: TextStyle(fontSize: 13, color: scheme.onSurface),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}
