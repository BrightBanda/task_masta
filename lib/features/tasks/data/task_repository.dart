import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../domain/task_draft.dart';
import '../domain/task_enums.dart';

class TaskRepository {
  TaskRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$TasksTable, Task> _live() =>
      _db.select(_db.tasks)..where((t) => t.deletedAt.isNull());

  Stream<List<Task>> watchAll() => _live().watch();

  Future<List<Task>> getAll() => _live().get();

  Future<Task> getById(String id) async {
    final task = await (_live()..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (task == null) throw StateError('That task no longer exists.');
    return task;
  }

  Future<Task> create(TaskDraft draft) async {
    _check(draft);
    final now = DateTime.now();
    final task = Task(
      id: const Uuid().v4(),
      title: draft.title.trim(),
      description: draft.description,
      status: TaskStatus.pending,
      priority: draft.priority,
      category: draft.category,
      dueDate: draft.dueDate,
      scheduledAt: draft.scheduledAt,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.tasks).insert(task);
    return task;
  }

  Future<void> update(String id, TaskDraft draft) async {
    _check(draft);
    final current = await getById(id);
    await _save(
      current.copyWith(
        title: draft.title.trim(),
        description: Value(draft.description),
        priority: draft.priority,
        category: Value(draft.category),
        dueDate: Value(draft.dueDate),
        scheduledAt: Value(draft.scheduledAt),
      ),
    );
  }

  Future<void> setCompleted(String id, bool completed) async {
    final current = await getById(id);
    await _save(
      current.copyWith(
        status: completed ? TaskStatus.completed : TaskStatus.pending,
      ),
    );
  }

  Future<void> delete(String id) async {
    final current = await getById(id);
    await _save(current.copyWith(deletedAt: Value(DateTime.now())));
  }

  Future<void> deleteAll() async {
    final now = DateTime.now();
    await (_db.update(_db.tasks)..where((t) => t.deletedAt.isNull())).write(
      TasksCompanion(deletedAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<void> _save(Task task) =>
      _db.update(_db.tasks).replace(task.copyWith(updatedAt: DateTime.now()));

  void _check(TaskDraft draft) {
    final error = draft.validate();
    if (error != null) throw ArgumentError(error);
  }
}
