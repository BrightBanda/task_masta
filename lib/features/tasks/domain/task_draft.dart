import 'task_enums.dart';

/// User-editable task fields, before they are saved.
class TaskDraft {
  const TaskDraft({
    required this.title,
    this.description,
    this.priority = TaskPriority.normal,
    this.category,
    this.dueDate,
    this.scheduledAt,
  });

  final String title;
  final String? description;
  final TaskPriority priority;
  final String? category;
  final String? dueDate;
  final DateTime? scheduledAt;

  /// Returns a message for the user, or null when the draft is valid.
  String? validate() {
    if (title.trim().isEmpty) return 'Title is required.';
    if (title.trim().length > 200) {
      return 'Title must be 200 characters or fewer.';
    }
    if ((description?.length ?? 0) > 2000) {
      return 'Description must be 2000 characters or fewer.';
    }
    return null;
  }
}
