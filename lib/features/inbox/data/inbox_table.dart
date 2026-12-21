import 'package:drift/drift.dart';

enum InboxStatus { unprocessed, processed, archived }

@DataClassName('InboxItem')
class InboxItems extends Table {
  TextColumn get id => text()();
  TextColumn get content => text()();
  TextColumn get status => textEnum<InboxStatus>()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
