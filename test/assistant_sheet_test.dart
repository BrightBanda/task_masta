import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:task_masta/app/app.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/assistant/data/assistant_api.dart';
import 'package:task_masta/features/assistant/data/chat_repository.dart';
import 'package:task_masta/features/assistant/data/chat_table.dart';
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

  test('an idle chat is forgotten after 30 minutes', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final chat = ChatRepository(db);
    const idle = Duration(minutes: 30);
    await chat.add(ChatRole.user, 'hello');

    final soon = DateTime.now().add(const Duration(minutes: 29));
    expect(await chat.clearIfIdle(idle, now: soon), isFalse);
    expect(await chat.getAll(), hasLength(1));

    final later = DateTime.now().add(const Duration(minutes: 31));
    expect(await chat.clearIfIdle(idle, now: later), isTrue);
    expect(await chat.getAll(), isEmpty);
    expect(await chat.clearIfIdle(idle, now: later), isFalse);
    await db.close();
  });

  testWidgets('a built-in greeting still appears in the chat', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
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

    await settle();
    await tester.tap(find.byTooltip('AI assistant'));
    await settle();
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.byTooltip('Send'));
    await settle();

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Hello! Ask me about your tasks.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });

  testWidgets('the Clear button empties the chat', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      await ChatRepository(db).add(ChatRole.user, 'an old question');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const TaskMastaApp(),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.byTooltip('AI assistant'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('an old question'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('an old question'), findsNothing);
    expect(find.text('No conversation yet.'), findsOneWidget);
    expect(find.text('Clear'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}
