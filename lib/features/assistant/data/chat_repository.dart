import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import 'chat_table.dart';

class ChatRepository {
  ChatRepository(this._db);

  final AppDatabase _db;

  SimpleSelectStatement<$ChatMessagesTable, ChatMessage> _ordered() =>
      _db.select(_db.chatMessages)..orderBy([(m) => OrderingTerm.asc(m.seq)]);

  Stream<List<ChatMessage>> watchAll() => _ordered().watch();

  Future<List<ChatMessage>> getAll() => _ordered().get();

  Future<void> clear() => _db.delete(_db.chatMessages).go();

  /// Clears the chat when nothing was said for [idle]. Returns whether it did.
  Future<bool> clearIfIdle(Duration idle, {DateTime? now}) async {
    final last =
        await (_db.select(_db.chatMessages)
              ..orderBy([(m) => OrderingTerm.desc(m.seq)])
              ..limit(1))
            .getSingleOrNull();
    if (last == null) return false;
    if ((now ?? DateTime.now()).difference(last.createdAt) < idle) return false;
    await clear();
    return true;
  }

  Future<void> add(ChatRole role, String content) => _db
      .into(_db.chatMessages)
      .insert(
        ChatMessagesCompanion.insert(
          role: role,
          content: content,
          createdAt: DateTime.now(),
        ),
      );
}
