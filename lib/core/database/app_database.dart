import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/assistant/data/chat_table.dart';
import '../../features/inbox/data/inbox_table.dart';
import '../../features/tasks/data/tasks_table.dart';
import '../../features/tasks/domain/task_enums.dart';

part 'app_database.g.dart';

/// The local database is the source of truth; the backend stores nothing.
@DriftDatabase(tables: [Tasks, InboxItems, ChatMessages])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'taskmasta'));

  @override
  int get schemaVersion => 1;
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
