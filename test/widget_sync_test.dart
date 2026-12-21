import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/core/dates.dart';
import 'package:task_masta/features/tasks/application/widget_sync.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';

void main() {
  test(
    'the widget gets the next week, overdue work, and done tasks last',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = TaskRepository(db);
      final now = DateTime(2026, 12, 22, 9);
      String day(int n) => dateKey(addDays(now, n));

      final done = await repo.create(TaskDraft(title: 'Done', dueDate: day(0)));
      await repo.setCompleted(done.id, true);
      await repo.create(TaskDraft(title: 'Open', dueDate: day(0)));
      await repo.create(TaskDraft(title: 'Late', dueDate: day(-2)));
      await repo.create(TaskDraft(title: 'Tomorrow', dueDate: day(1)));
      await repo.create(TaskDraft(title: 'Far', dueDate: day(20)));
      await repo.create(const TaskDraft(title: 'No date'));

      final json = jsonDecode(widgetPayload(await repo.getAll(), now)) as List;
      final today = [
        for (final e in json)
          if (e['d'] == day(0)) '${e['t']}${e['x'] as bool ? '*' : ''}',
      ];
      expect(today, unorderedEquals(['Open', 'Late', 'Done*']));
      expect(today.last, 'Done*');
      expect(json.where((e) => e['d'] == day(1)).single['t'], 'Tomorrow');
      expect(json.any((e) => e['t'] == 'Far' || e['t'] == 'No date'), isFalse);
      await db.close();
    },
  );
}
