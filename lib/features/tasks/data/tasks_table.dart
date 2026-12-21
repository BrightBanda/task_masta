import 'package:drift/drift.dart';

import '../domain/task_enums.dart';

@DataClassName('Task')
class Tasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text().nullable()();
  TextColumn get status => textEnum<TaskStatus>()();
  TextColumn get priority => textEnum<TaskPriority>()();
  TextColumn get category => text().nullable()();

  /// Date only, `YYYY-MM-DD`.
  TextColumn get dueDate => text().nullable()();
  DateTimeColumn get scheduledAt => dateTime().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft delete, so a future sync can propagate deletions.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
