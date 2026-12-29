import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/core/dates.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';
import 'package:task_masta/features/tasks/domain/task_enums.dart';

void main() {
  testWidgets('quick add, section counts and calendar views', (tester) async {
    // A small phone, to catch overflows.
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    final tasks = TaskRepository(db);
    final now = DateTime.now();

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    await tester.runAsync(
      () => tasks.create(
        TaskDraft(
          title: 'A timed task with a rather long title that has to wrap',
          scheduledAt: DateTime(now.year, now.month, now.day, 9, 30),
        ),
      ),
    );
    // More than a month cell can show, with enlarged system text.
    await tester.runAsync(() async {
      for (var i = 0; i < 4; i++) {
        await tasks.create(
          TaskDraft(title: 'Later $i', dueDate: dateKey(addDays(now, 1))),
        );
      }
    });
    tester.platformDispatcher.textScaleFactorTestValue = 1.15;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
      ),
    );
    await settle();
    expect(find.text('Today  1'), findsOneWidget);

    // A title is all that is needed.
    await tester.tap(find.text('New task'));
    await settle();
    await tester.enterText(find.byType(TextField).first, 'Buy milk');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    final added = (await tester.runAsync(tasks.getAll))!
        .singleWhere((t) => t.title == 'Buy milk');
    expect(added.dueDate, dateKey(now));
    expect(added.priority, TaskPriority.normal);
    expect(find.text('Today  2'), findsOneWidget);

    await tester.tap(find.text('Calendar'));
    await settle();
    expect(tester.takeException(), isNull);
    for (final mode in ['Week', 'Day']) {
      await tester.tap(find.text(mode));
      await settle();
      expect(find.textContaining('A timed task'), findsOneWidget);
      expect(find.text('Buy milk'), findsOneWidget);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}
