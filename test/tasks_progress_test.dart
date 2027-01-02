import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/core/dates.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';
import 'package:task_masta/features/tasks/domain/task_filters.dart';

void main() {
  test('finishing overdue work raises progress; old work is ignored', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = TaskRepository(db);
    final now = DateTime.now();
    String day(int n) => dateKey(addDays(now, n));
    await repo.create(TaskDraft(title: 'Today', dueDate: day(0)));
    final late = await repo.create(TaskDraft(title: 'Late', dueDate: day(-2)));
    await repo.create(TaskDraft(title: 'Tomorrow', dueDate: day(1)));
    await repo.create(const TaskDraft(title: 'No date'));

    expect(todayProgress(await repo.getAll(), now), (
      done: 0,
      total: 2,
      overdue: 1,
    ));
    await repo.setCompleted(late.id, true);
    final tasks = await repo.getAll();
    expect(todayProgress(tasks, now), (done: 1, total: 2, overdue: 0));
    // By tomorrow, that finished task no longer counts.
    expect(todayProgress(tasks, addDays(now, 1)).done, 0);
    await db.close();
  });

  testWidgets('swiping completes a task and progress ignores the tab', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = TaskRepository(db);
    final now = DateTime.now();
    await tester.runAsync(() async {
      for (final title in ['First', 'Second']) {
        await repo.create(TaskDraft(title: title, dueDate: dateKey(now)));
      }
      await repo.create(
        TaskDraft(title: 'Later', dueDate: dateKey(addDays(now, 1))),
      );
    });
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
      ),
    );
    await settle();
    expect(find.text('0 of 2 done'), findsOneWidget);

    await tester.drag(find.text('First'), const Offset(600, 0));
    await settle();
    expect(find.text('1 of 2 done'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);

    await tester.tap(find.textContaining('Upcoming'));
    await settle();
    expect(find.text('1 of 2 done'), findsOneWidget);

    // Here a completed task leaves the list.
    await tester.drag(find.text('Later'), const Offset(-600, 0));
    await settle();
    expect(find.text('Later'), findsNothing);
    final later = (await tester.runAsync(repo.getAll))!
        .singleWhere((t) => t.title == 'Later');
    expect(later.isDone, isTrue);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}
