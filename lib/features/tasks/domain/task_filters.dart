import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import 'task_enums.dart';

enum TaskTab {
  today('Today'),
  upcoming('Upcoming'),
  all('All tasks'),
  completed('Completed');

  const TaskTab(this.label);
  final String label;
}

extension TaskDates on Task {
  bool get isDone => status == TaskStatus.completed;

  String? get scheduledDay =>
      scheduledAt == null ? null : dateKey(scheduledAt!);

  /// The date used for sorting and for Upcoming.
  String? get primaryDay => dueDate ?? scheduledDay;

  bool isOn(String day) => dueDate == day || scheduledDay == day;

  bool get isUnscheduled => dueDate == null && scheduledAt == null;
}

List<Task> filterTasks(List<Task> tasks, TaskTab tab, DateTime now) {
  final today = dateKey(now);
  bool matches(Task t) => switch (tab) {
    // Overdue work stays on Today until it is done.
    TaskTab.today =>
      t.isOn(today) || (!t.isDone && (t.primaryDay?.compareTo(today) ?? 0) < 0),
    TaskTab.upcoming => !t.isDone && (t.primaryDay?.compareTo(today) ?? 0) > 0,
    TaskTab.all => true,
    TaskTab.completed => t.isDone,
  };

  // Undated tasks sort last.
  String sortKey(Task t) => t.primaryDay ?? '9999-99-99';
  return tasks.where(matches).toList()
    ..sort((a, b) => sortKey(a).compareTo(sortKey(b)));
}
