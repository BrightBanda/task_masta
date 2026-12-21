import 'package:drift/drift.dart';

enum ChatRole { user, assistant }

@DataClassName('ChatMessage')
class ChatMessages extends Table {
  /// Auto-increment keeps messages in the order they were written.
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get role => textEnum<ChatRole>()();
  TextColumn get content => text()();
  DateTimeColumn get createdAt => dateTime()();
}
