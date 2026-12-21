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
