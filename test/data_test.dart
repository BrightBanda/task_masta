import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/assistant/application/apply_proposal.dart';
import 'package:task_masta/features/assistant/domain/proposal.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';
import 'package:task_masta/features/tasks/domain/task_enums.dart';
import 'package:task_masta/features/tasks/domain/task_filters.dart';

void main() {
  late AppDatabase db;
  late TaskRepository tasks;
  late ProposalApplier applier;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    tasks = TaskRepository(db);
    applier = ProposalApplier(db, tasks);
  });
  tearDown(() => db.close());

  test('delete hides the task but keeps a tombstone for sync', () async {
    final task = await tasks.create(const TaskDraft(title: ' Milk '));
    expect(task.title, 'Milk');
    await tasks.delete(task.id);
    expect(await tasks.getAll(), isEmpty);
    expect((await db.select(db.tasks).getSingle()).deletedAt, isNotNull);
  });

  test('editing can clear a date', () async {
    final task = await tasks.create(
      const TaskDraft(title: 'A', dueDate: '2026-12-22'),
    );
    await tasks.update(task.id, const TaskDraft(title: 'A'));
    expect((await tasks.getById(task.id)).dueDate, isNull);
  });

  test('a proposal changes only the fields it names', () async {
    final task = await tasks.create(
      const TaskDraft(title: 'A', category: 'Home', dueDate: '2026-12-22'),
    );
    await applier.apply([
      Operation.fromJson({
        'type': 'reschedule_task',
        'taskId': task.id,
        'dueDate': '2026-12-24',
      }),
    ]);
    final after = await tasks.getById(task.id);
    expect(after.dueDate, '2026-12-24');
    expect(after.category, 'Home');
    expect(after.status, TaskStatus.pending);
  });

  test('a failing proposal applies nothing', () async {
    await expectLater(
      applier.apply(const [
        CreateTask(TaskChanges(title: 'New')),
        CompleteTask('missing'),
      ]),
      throwsStateError,
    );
    expect(await tasks.getAll(), isEmpty);
  });

  test('invalid AI values are rejected', () {
    for (final task in [
      {'title': 'x', 'priority': 'urgent'},
      {'title': 'x', 'dueDate': '2026-02-30'},
    ]) {
      expect(
        () => Operation.fromJson({'type': 'create_task', 'task': task}),
        throwsFormatException,
      );
    }
  });

  test('today includes overdue work, upcoming does not', () async {
    await tasks.create(const TaskDraft(title: 'late', dueDate: '2026-12-20'));
    await tasks.create(const TaskDraft(title: 'later', dueDate: '2026-12-25'));
    final all = await tasks.getAll();
    final now = DateTime(2026, 12, 21);
    expect(filterTasks(all, TaskTab.today, now).single.title, 'late');
    expect(filterTasks(all, TaskTab.upcoming, now).single.title, 'later');
  });

  test('a proposal can delete one task or all of them', () async {
    final a = await tasks.create(const TaskDraft(title: 'a'));
    await tasks.create(const TaskDraft(title: 'b'));
    await applier.apply([
      Operation.fromJson({'type': 'delete_task', 'taskId': a.id}),
    ]);
    expect((await tasks.getAll()).single.title, 'b');
    await applier.apply([
      Operation.fromJson({'type': 'delete_all_tasks'}),
    ]);
    expect(await tasks.getAll(), isEmpty);
    // Kept as tombstones for a future sync.
    expect(await db.select(db.tasks).get(), hasLength(2));
  });
}
