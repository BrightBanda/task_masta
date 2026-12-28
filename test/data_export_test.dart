import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/assistant/data/chat_repository.dart';
import 'package:task_masta/features/assistant/data/chat_table.dart';
import 'package:task_masta/features/export/data/data_export_service.dart';
import 'package:task_masta/features/inbox/data/inbox_repository.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';

void main() {
  test('exports live tasks, inbox notes and chat as JSON', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final tasks = TaskRepository(db);
    final inbox = InboxRepository(db);
    final chat = ChatRepository(db);

    final kept = await tasks.create(
      const TaskDraft(title: 'Keep me', category: 'Work'),
    );
    final gone = await tasks.create(const TaskDraft(title: 'Delete me'));
    await tasks.delete(gone.id);
    await inbox.add('Remember this');
    await chat.add(ChatRole.user, 'hello');

    final raw = await DataExportService(db).buildJson();
    final json = jsonDecode(raw) as Map<String, dynamic>;

    expect(json['app'], 'TaskMasta');
    expect(json['version'], 1);
    expect(json['exportedAt'], isA<String>());

    final exportedTasks = json['tasks'] as List<dynamic>;
    expect(exportedTasks, hasLength(1));
    expect((exportedTasks.single as Map<String, dynamic>)['id'], kept.id);
    expect((exportedTasks.single as Map<String, dynamic>)['title'], 'Keep me');

    final exportedNotes = json['inbox'] as List<dynamic>;
    expect(exportedNotes, hasLength(1));
    expect(
      (exportedNotes.single as Map<String, dynamic>)['content'],
      'Remember this',
    );

    final exportedChat = json['chat'] as List<dynamic>;
    expect(exportedChat, hasLength(1));
    expect((exportedChat.single as Map<String, dynamic>)['role'], 'user');
    expect((exportedChat.single as Map<String, dynamic>)['content'], 'hello');

    await db.close();
  });
}
