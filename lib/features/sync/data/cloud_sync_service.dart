import 'dart:convert';

import '../../../core/database/app_database.dart';
import '../../inbox/data/inbox_table.dart';
import '../../tasks/domain/task_enums.dart';
import 'sync_backend.dart';

class SyncResult {
  const SyncResult({
    required this.tasks,
    required this.inbox,
    required this.uploaded,
    required this.changedLocally,
  });

  final int tasks;
  final int inbox;

  /// Whether the merged snapshot was written back to the cloud.
  final bool uploaded;

  /// Whether the merge wrote remote changes into the local database.
  final bool changedLocally;
}

/// Merges the local database with the user's cloud snapshot and pushes the
/// result back. Both sides keep tombstones (`deletedAt`); for each record the
/// copy with the newest `updatedAt` wins, so offline edits on two devices
/// converge without a server.
class CloudSyncService {
  CloudSyncService(this._db, this._backend);

  final AppDatabase _db;
  final SyncBackend _backend;

  static String pathFor(String uid) => 'users/$uid/taskmasta-sync.json';

  Future<SyncResult> sync(String uid) async {
    final raw = await _backend.download(pathFor(uid));

    final localTasks = await _db.select(_db.tasks).get();
    final localInbox = await _db.select(_db.inboxItems).get();

    var remoteTasks = <Task>[];
    var remoteInbox = <InboxItem>[];
    if (raw != null) {
      final decoded = _decodeSnapshot(raw);
      remoteTasks = decoded.tasks;
      remoteInbox = decoded.inbox;
    }

    final tasks = _merge(
      localTasks,
      remoteTasks,
      (t) => t.id,
      (t) => t.updatedAt,
    );
    final inbox = _merge(
      localInbox,
      remoteInbox,
      (i) => i.id,
      (i) => i.updatedAt,
    );

    final localTaskKeys = {
      for (final t in localTasks) t.id: jsonEncode(taskToJson(t)),
    };
    final localInboxKeys = {
      for (final i in localInbox) i.id: jsonEncode(inboxToJson(i)),
    };

    final changedTasks = [
      for (final t in tasks.values)
        if (localTaskKeys[t.id] != jsonEncode(taskToJson(t))) t,
    ];
    final changedInbox = [
      for (final i in inbox.values)
        if (localInboxKeys[i.id] != jsonEncode(inboxToJson(i))) i,
    ];

    if (changedTasks.isNotEmpty || changedInbox.isNotEmpty) {
      await _db.transaction(() async {
        for (final task in changedTasks) {
          await _db.into(_db.tasks).insertOnConflictUpdate(task);
        }
        for (final item in changedInbox) {
          await _db.into(_db.inboxItems).insertOnConflictUpdate(item);
        }
      });
    }

    final remoteTaskKeys = {
      for (final t in remoteTasks) t.id: jsonEncode(taskToJson(t)),
    };
    final remoteInboxKeys = {
      for (final i in remoteInbox) i.id: jsonEncode(inboxToJson(i)),
    };
    final needsUpload =
        raw == null ||
        tasks.values.any(
          (t) => remoteTaskKeys[t.id] != jsonEncode(taskToJson(t)),
        ) ||
        inbox.values.any(
          (i) => remoteInboxKeys[i.id] != jsonEncode(inboxToJson(i)),
        );

    if (needsUpload) {
      final taskList = tasks.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      final inboxList = inbox.values.toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      final payload = jsonEncode({
        'version': 1,
        'syncedAt': DateTime.now().toUtc().toIso8601String(),
        'tasks': [for (final t in taskList) taskToJson(t)],
        'inbox': [for (final i in inboxList) inboxToJson(i)],
      });
      await _backend.upload(pathFor(uid), payload);
    }

    return SyncResult(
      tasks: tasks.length,
      inbox: inbox.length,
      uploaded: needsUpload,
      changedLocally: changedTasks.isNotEmpty || changedInbox.isNotEmpty,
    );
  }
}

class _Snapshot {
  const _Snapshot(this.tasks, this.inbox);

  final List<Task> tasks;
  final List<InboxItem> inbox;
}

_Snapshot _decodeSnapshot(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) return const _Snapshot([], []);
    final tasks = <Task>[];
    for (final entry in decoded['tasks'] as List? ?? const []) {
      try {
        tasks.add(taskFromJson(Map<String, dynamic>.from(entry as Map)));
      } catch (_) {
        // Skip a malformed record rather than failing the whole sync.
      }
    }
    final inbox = <InboxItem>[];
    for (final entry in decoded['inbox'] as List? ?? const []) {
      try {
        inbox.add(inboxFromJson(Map<String, dynamic>.from(entry as Map)));
      } catch (_) {
        // Skip a malformed record rather than failing the whole sync.
      }
    }
    return _Snapshot(tasks, inbox);
  } catch (_) {
    // Corrupt snapshot: recover by uploading the local copy.
    return const _Snapshot([], []);
  }
}

Map<String, T> _merge<T>(
  Iterable<T> local,
  Iterable<T> remote,
  String Function(T) idOf,
  DateTime Function(T) updatedOf,
) {
  final merged = <String, T>{};
  for (final item in local) {
    merged[idOf(item)] = item;
  }
  for (final item in remote) {
    final id = idOf(item);
    final current = merged[id];
    if (current == null || updatedOf(item).isAfter(updatedOf(current))) {
      merged[id] = item;
    }
  }
  return merged;
}

Map<String, Object?> taskToJson(Task task) => {
  'id': task.id,
  'title': task.title,
  'description': task.description,
  'status': task.status.name,
  'priority': task.priority.name,
  'category': task.category,
  'dueDate': task.dueDate,
  'scheduledAt': task.scheduledAt?.toUtc().toIso8601String(),
  'createdAt': task.createdAt.toUtc().toIso8601String(),
  'updatedAt': task.updatedAt.toUtc().toIso8601String(),
  'deletedAt': task.deletedAt?.toUtc().toIso8601String(),
};

Task taskFromJson(Map<String, dynamic> json) {
  final createdAt = _requiredDate(json['createdAt']);
  final updatedAt = _requiredDate(json['updatedAt']);
  return Task(
    id: json['id'] as String,
    title: json['title'] as String,
    description: json['description'] as String?,
    status: TaskStatus.values.byName(json['status'] as String),
    priority: TaskPriority.values.byName(json['priority'] as String),
    category: json['category'] as String?,
    dueDate: json['dueDate'] as String?,
    scheduledAt: _date(json['scheduledAt']),
    createdAt: createdAt,
    updatedAt: updatedAt,
    deletedAt: _date(json['deletedAt']),
  );
}

Map<String, Object?> inboxToJson(InboxItem item) => {
  'id': item.id,
  'content': item.content,
  'status': item.status.name,
  'createdAt': item.createdAt.toUtc().toIso8601String(),
  'updatedAt': item.updatedAt.toUtc().toIso8601String(),
  'deletedAt': item.deletedAt?.toUtc().toIso8601String(),
};

InboxItem inboxFromJson(Map<String, dynamic> json) => InboxItem(
  id: json['id'] as String,
  content: json['content'] as String,
  status: InboxStatus.values.byName(json['status'] as String),
  createdAt: _requiredDate(json['createdAt']),
  updatedAt: _requiredDate(json['updatedAt']),
  deletedAt: _date(json['deletedAt']),
);

DateTime? _date(Object? value) {
  if (value is! String || value.isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  // Drift stores timestamps with second precision; match it so a round trip
  // through the database compares equal to the cloud copy.
  return DateTime.fromMillisecondsSinceEpoch(
    (parsed.millisecondsSinceEpoch ~/ 1000) * 1000,
    isUtc: true,
  );
}

DateTime _requiredDate(Object? value) {
  final date = _date(value);
  if (date == null) throw const FormatException('Missing date');
  return date;
}
