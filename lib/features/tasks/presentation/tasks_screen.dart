import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/dates.dart';
import '../../../core/widgets/common.dart';
import '../application/task_providers.dart';
import '../domain/task_filters.dart';
import 'task_card.dart';
import 'task_editor.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  var _tab = TaskTab.today;

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider);
    final loaded = tasks.value;
    // "All tasks 12": how many are in each section.
    String label(TaskTab tab) => loaded == null
        ? tab.label
        : '${tab.label}  ${filterTasks(loaded, tab, DateTime.now()).length}';
    return ListView(
      padding: pagePadding,
      children: [
        const ScreenHeader('Tasks', 'Manage individual tasks.'),
        FilledButton(
          // From Upcoming, start with tomorrow so the task shows up there.
          onPressed: () => openTaskEditor(
            context,
            initialDueDate: _tab == TaskTab.upcoming
                ? dateKey(addDays(DateTime.now(), 1))
                : null,
          ),
          child: const Text('New task'),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final tab in TaskTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label(tab)),
                    selected: tab == _tab,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...tasks.when(
          loading: () => [const Center(child: CircularProgressIndicator())],
          error: (e, _) => [EmptyState('Could not load your tasks.\n$e')],
          data: (all) {
            final visible = filterTasks(all, _tab, DateTime.now());
            if (visible.isEmpty) return [const EmptyState('No tasks here.')];
            return [
              for (final task in visible)
                TaskCard(task, key: ValueKey(task.id)),
            ];
          },
        ),
      ],
    );
  }
}
