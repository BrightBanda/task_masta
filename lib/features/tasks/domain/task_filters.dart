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

/// Progress through today's work, whichever tab is open.
///
/// Overdue tasks finished today count as done; they leave the Today list, but
/// finishing one must not shrink the total. There is no completion date, so
/// the last change stands in for it.
({int done, int total, int overdue}) todayProgress(
  List<Task> tasks,
  DateTime now,
) {
  final today = dateKey(now);
  bool late(Task t) => (t.primaryDay?.compareTo(today) ?? 0) < 0;
  final open = filterTasks(tasks, TaskTab.today, now).where((t) => !t.isDone);
  final done = tasks.where(
    (t) =>
        t.isDone &&
        (t.isOn(today) || (late(t) && dateKey(t.updatedAt) == today)),
  );
  return (
    done: done.length,
    total: done.length + open.length,
    overdue: open.where(late).length,
  );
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
