import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../tasks/application/task_providers.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_draft.dart';
import '../../tasks/domain/task_enums.dart';
import '../domain/proposal.dart';

/// Applies an approved proposal. All operations succeed or none do.
class ProposalApplier {
  ProposalApplier(this._db, this._tasks);

  final AppDatabase _db;
  final TaskRepository _tasks;

  Future<void> apply(List<Operation> operations) => _db.transaction(() async {
    for (final op in operations) {
      switch (op) {
        case CreateTask(:final task):
          await _tasks.create(
            TaskDraft(
              title: task.title ?? '',
              description: task.description,
              priority: task.priority ?? TaskPriority.normal,
              category: task.category,
              dueDate: task.dueDate,
              scheduledAt: task.scheduledAt,
            ),
          );
        case UpdateTask(:final taskId, :final changes):
          final current = await _tasks.getById(taskId);
          await _tasks.update(
            taskId,
            TaskDraft(
              title: changes.title ?? current.title,
              description: changes.description ?? current.description,
              priority: changes.priority ?? current.priority,
              category: changes.category ?? current.category,
              dueDate: changes.dueDate ?? current.dueDate,
              scheduledAt: changes.scheduledAt ?? current.scheduledAt,
            ),
          );
          if (changes.status != null) {
            await _tasks.setCompleted(
              taskId,
              changes.status == TaskStatus.completed,
            );
          }
        case CompleteTask(:final taskId):
          await _tasks.setCompleted(taskId, true);
        case DeleteTask(:final taskId):
          await _tasks.delete(taskId);
        case DeleteAllTasks():
          await _tasks.deleteAll();
      }
    }
  });
}

final proposalApplierProvider = Provider<ProposalApplier>(
  (ref) => ProposalApplier(
    ref.watch(databaseProvider),
    ref.watch(taskRepositoryProvider),
  ),
);
