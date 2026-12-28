import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../sync/data/cloud_sync_service.dart';

/// Builds a readable JSON backup of the local data (live tasks, inbox notes
/// and chat history). Used by the Profile → Data export.
class DataExportService {
  DataExportService(this._db);

  final AppDatabase _db;

  Future<String> buildJson() async {
    final tasks = await (_db.select(_db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .get();
    final notes = await (_db.select(_db.inboxItems)
          ..where((i) => i.deletedAt.isNull())
          ..orderBy([(i) => OrderingTerm.asc(i.createdAt)]))
        .get();
    final chat = await (_db.select(_db.chatMessages)
          ..orderBy([(m) => OrderingTerm.asc(m.seq)]))
        .get();

    return const JsonEncoder.withIndent('  ').convert({
      'app': 'TaskMasta',
      'version': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'tasks': [for (final t in tasks) taskToJson(t)],
      'inbox': [for (final n in notes) inboxToJson(n)],
      'chat': [
        for (final m in chat)
          {
            'role': m.role.name,
            'content': m.content,
            'createdAt': m.createdAt.toUtc().toIso8601String(),
          },
      ],
    });
  }
}
