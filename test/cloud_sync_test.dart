import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_masta/core/database/app_database.dart';
import 'package:task_masta/features/inbox/data/inbox_repository.dart';
import 'package:task_masta/features/inbox/data/inbox_table.dart';
import 'package:task_masta/features/sync/data/cloud_sync_service.dart';
import 'package:task_masta/features/sync/data/sync_backend.dart';
import 'package:task_masta/features/tasks/data/task_repository.dart';
import 'package:task_masta/features/tasks/domain/task_draft.dart';
import 'package:task_masta/features/tasks/domain/task_enums.dart';

class _MemoryBackend implements SyncBackend {
  final Map<String, String> files = {};
  int uploads = 0;

  @override
  Future<String?> download(String path) async => files[path];

  @override
  Future<void> upload(String path, String contents) async {
    files[path] = contents;
    uploads++;
  }

  void putSnapshot(String uid, Map<String, Object?> snapshot) {
    files[CloudSyncService.pathFor(uid)] = jsonEncode(snapshot);
  }
}

Task _task(
  String id, {
  String title = 'Task',
  DateTime? updatedAt,
  DateTime? deletedAt,
}) {
  final time = updatedAt ?? DateTime.utc(2026, 1, 1);
  return Task(
    id: id,
    title: title,
    status: TaskStatus.pending,
    priority: TaskPriority.normal,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: time,
    deletedAt: deletedAt,
  );
}

InboxItem _note(String id, String content, DateTime updatedAt) => InboxItem(
  id: id,
  content: content,
  status: InboxStatus.unprocessed,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: updatedAt,
);

void main() {
  late AppDatabase db;
  late _MemoryBackend backend;
  late CloudSyncService sync;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    backend = _MemoryBackend();
    sync = CloudSyncService(db, backend);
  });
  tearDown(() => db.close());

  test('first sync uploads local data and the next one is a no-op', () async {
    final tasks = TaskRepository(db);
    await tasks.create(const TaskDraft(title: 'Local'));
    await InboxRepository(db).add('Note');

    final first = await sync.sync('uid');
    expect(first.uploaded, isTrue);
    expect(first.changedLocally, isFalse);
    expect(first.tasks, 1);
    expect(first.inbox, 1);

    final second = await sync.sync('uid');
    expect(second.uploaded, isFalse);
    expect(second.changedLocally, isFalse);
    expect(backend.uploads, 1);
  });

  test('the newest copy of a record wins, whichever side it is on', () async {
    await db
        .into(db.tasks)
        .insert(
          _task('a', title: 'local old', updatedAt: DateTime.utc(2026, 1, 1)),
        );
    await db
        .into(db.tasks)
        .insert(
          _task('b', title: 'local new', updatedAt: DateTime.utc(2026, 3, 1)),
        );
    backend.putSnapshot('uid', {
      'version': 1,
      'tasks': [
        taskToJson(
          _task('a', title: 'remote new', updatedAt: DateTime.utc(2026, 2, 1)),
        ),
        taskToJson(
          _task('b', title: 'remote old', updatedAt: DateTime.utc(2026, 1, 1)),
        ),
        taskToJson(
          _task('c', title: 'only remote', updatedAt: DateTime.utc(2026, 1, 1)),
        ),
      ],
      'inbox': const [],
    });

    final result = await sync.sync('uid');
    expect(result.changedLocally, isTrue);
    expect(result.uploaded, isTrue);

    final byId = {for (final t in await db.select(db.tasks).get()) t.id: t};
    expect(byId['a']!.title, 'remote new');
    expect(byId['b']!.title, 'local new');
    expect(byId['c']!.title, 'only remote');

    final stored = jsonDecode(backend.files[CloudSyncService.pathFor('uid')]!);
    final titles = {
      for (final t in stored['tasks'] as List) t['id']: t['title'],
    };
    expect(titles, {'a': 'remote new', 'b': 'local new', 'c': 'only remote'});
  });

  test('tombstones travel both ways', () async {
    await db
        .into(db.tasks)
        .insert(
          _task(
            'local-deleted',
            updatedAt: DateTime.utc(2026, 3, 1),
            deletedAt: DateTime.utc(2026, 3, 1),
          ),
        );
    await db
        .into(db.tasks)
        .insert(
          _task(
            'remote-deleted',
            title: 'Alive here',
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        );
    backend.putSnapshot('uid', {
      'version': 1,
      'tasks': [
        taskToJson(
          _task(
            'remote-deleted',
            updatedAt: DateTime.utc(2026, 2, 1),
            deletedAt: DateTime.utc(2026, 2, 1),
          ),
        ),
      ],
      'inbox': const [],
    });

    await sync.sync('uid');

    final live = await TaskRepository(db).getAll();
    expect(live, isEmpty);
    final all = await db.select(db.tasks).get();
    expect(all, hasLength(2));
    expect(all.every((t) => t.deletedAt != null), isTrue);

    final stored = jsonDecode(backend.files[CloudSyncService.pathFor('uid')]!);
    final tasks = stored['tasks'] as List;
    expect(tasks, hasLength(2));
    expect(tasks.every((t) => t['deletedAt'] != null), isTrue);
  });

  test('inbox notes merge too', () async {
    await db
        .into(db.inboxItems)
        .insert(
          _note('n1', 'local note', DateTime.utc(2026, 1, 1)),
        );
    backend.putSnapshot('uid', {
      'version': 1,
      'tasks': const [],
      'inbox': [
        inboxToJson(_note('n1', 'remote note', DateTime.utc(2026, 2, 1))),
        inboxToJson(_note('n2', 'new note', DateTime.utc(2026, 2, 1))),
      ],
    });

    final result = await sync.sync('uid');
    expect(result.inbox, 2);
    expect(result.changedLocally, isTrue);

    final notes = await db.select(db.inboxItems).get();
    expect({for (final n in notes) n.id: n.content}, {
      'n1': 'remote note',
      'n2': 'new note',
    });
  });

  test('a corrupt remote snapshot recovers by uploading local data', () async {
    final tasks = TaskRepository(db);
    await tasks.create(const TaskDraft(title: 'Keep me'));
    backend.files[CloudSyncService.pathFor('uid')] = 'not json';

    final result = await sync.sync('uid');
    expect(result.uploaded, isTrue);
    expect((await tasks.getAll()).single.title, 'Keep me');
  });
}
