import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/assistant/data/assistant_api.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';

void main() {
  testWidgets('suggestions rotate and deleting needs confirmation', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    final tasks = TaskRepository(db);
    final api = AssistantApi(
      MockClient(
        (_) async => http.Response(
          '{"message":"Ready.","operations":[{"type":"delete_all_tasks"}]}',
          200,
        ),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<int> count() async => (await tester.runAsync(tasks.getAll))!.length;

    await tester.runAsync(
      () => tasks.create(const TaskDraft(title: 'Keep me')),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          assistantApiProvider.overrideWithValue(api),
        ],
        child: const TaskMastaApp(),
      ),
    );
    await settle();
    await tester.tap(find.byTooltip('AI assistant'));
    await settle();

    expect(find.text('Summarise my tasks'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await settle();
    expect(find.text('Summarise my tasks'), findsNothing);
    await tester.tap(find.text('What should I do first?'));
    await settle();
    // Filled in, not sent.
    expect(find.text('Apply'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'What should I do first?',
    );
    await tester.tap(find.byTooltip('Send'));
    await settle();

    await tester.tap(find.text('Apply'));
    await settle();
    expect(find.textContaining('Delete ALL your tasks (1)'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle();
    expect(await count(), 1);

    await tester.tap(find.text('Apply'));
    await settle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await settle();
    expect(await count(), 0);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}
