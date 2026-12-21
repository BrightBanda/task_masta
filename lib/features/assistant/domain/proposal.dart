import '../../../core/dates.dart';
import '../../tasks/domain/task_enums.dart';

/// A change the AI suggests. Nothing here is saved until the user applies it.
sealed class Operation {
  const Operation();

  factory Operation.fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'create_task':
        return CreateTask(TaskChanges.fromJson(_map(json['task'])));
      case 'update_task':
        return UpdateTask(
          _id(json),
          TaskChanges.fromJson(_map(json['changes'])),
        );
      case 'complete_task':
        return CompleteTask(_id(json));
      case 'delete_task':
        return DeleteTask(_id(json));
      case 'delete_all_tasks':
        return const DeleteAllTasks();
      case 'reschedule_task':
        return UpdateTask(_id(json), TaskChanges.fromJson(json));
      default:
        throw const FormatException('The AI suggested an unknown action.');
    }
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is Map<String, dynamic>) return value;
    throw const FormatException('The AI reply was incomplete.');
  }

  static String _id(Map<String, dynamic> json) {
    final id = json['taskId'];
    if (id is String && id.isNotEmpty) return id;
    throw const FormatException('The AI reply was missing a task.');
  }
}

class CreateTask extends Operation {
  const CreateTask(this.task);
  final TaskChanges task;
}

class UpdateTask extends Operation {
  const UpdateTask(this.taskId, this.changes);
  final String taskId;
  final TaskChanges changes;
}

class CompleteTask extends Operation {
  const CompleteTask(this.taskId);
  final String taskId;
}

class DeleteTask extends Operation {
  const DeleteTask(this.taskId);
  final String taskId;
}

class DeleteAllTasks extends Operation {
  const DeleteAllTasks();
}

/// Task fields set by the AI. A null field means "leave it as it is".
class TaskChanges {
  const TaskChanges({
    this.title,
    this.description,
    this.status,
    this.priority,
    this.category,
    this.dueDate,
    this.scheduledAt,
  });

  factory TaskChanges.fromJson(Map<String, dynamic> json) {
    String? text(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    T? option<T extends Enum>(String key, List<T> values) {
      final name = text(key);
      if (name == null) return null;
      return values.asNameMap()[name] ??
          (throw FormatException('The AI used an invalid $key.'));
    }

    final due = text('dueDate');
    if (due != null &&
        (DateTime.tryParse(due) == null || dateKey(parseDateKey(due)) != due)) {
      throw const FormatException('The AI suggested an invalid date.');
    }
    final time = text('scheduledAt');
    final scheduled = time == null ? null : DateTime.tryParse(time);
    if (time != null && scheduled == null) {
      throw const FormatException('The AI suggested an invalid time.');
    }

    return TaskChanges(
      title: text('title'),
      description: text('description'),
      status: option('status', TaskStatus.values),
      priority: option('priority', TaskPriority.values),
      category: text('category'),
      dueDate: due,
      scheduledAt: scheduled?.toLocal(),
    );
  }

  final String? title;
  final String? description;
  final TaskStatus? status;
  final TaskPriority? priority;
  final String? category;
  final String? dueDate;
  final DateTime? scheduledAt;
}

class Proposal {
  const Proposal({required this.message, required this.operations});

  factory Proposal.fromJson(Map<String, dynamic> json) {
    final operations = json['operations'];
    if (operations is! List) {
      throw const FormatException('The AI reply was incomplete.');
    }
    return Proposal(
      message: json['message'] is String ? json['message'] as String : '',
      operations: [
        for (final op in operations)
          Operation.fromJson(op as Map<String, dynamic>),
      ],
    );
  }

  final String message;
  final List<Operation> operations;
}
