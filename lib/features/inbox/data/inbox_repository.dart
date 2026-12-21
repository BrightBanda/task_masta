import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import 'inbox_table.dart';

class InboxRepository {
  InboxRepository(this._db);

  final AppDatabase _db;

  Stream<List<InboxItem>> watchUnprocessed() =>
      (_db.select(_db.inboxItems)
            ..where(
              (i) =>
                  i.deletedAt.isNull() &
                  i.status.equalsValue(InboxStatus.unprocessed),
            )
            ..orderBy([(i) => OrderingTerm.desc(i.createdAt)]))
          .watch();

  Future<void> add(String content) async {
    final now = DateTime.now();
    await _db
        .into(_db.inboxItems)
        .insert(
          InboxItem(
            id: const Uuid().v4(),
            content: _clean(content),
            status: InboxStatus.unprocessed,
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> edit(String id, String content) =>
      _write(id, InboxItemsCompanion(content: Value(_clean(content))));

  Future<void> setStatus(String id, InboxStatus status) =>
      _write(id, InboxItemsCompanion(status: Value(status)));

  Future<void> delete(String id) =>
      _write(id, InboxItemsCompanion(deletedAt: Value(DateTime.now())));

  Future<void> _write(String id, InboxItemsCompanion changes) =>
      (_db.update(_db.inboxItems)..where((i) => i.id.equals(id))).write(
        changes.copyWith(updatedAt: Value(DateTime.now())),
      );

  String _clean(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) throw ArgumentError('A note cannot be empty.');
    return trimmed;
  }
}
