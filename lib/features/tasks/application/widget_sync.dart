import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../domain/task_filters.dart';
import 'task_providers.dart';

const _androidWidget = 'com.example.task_masta.TaskWidgetProvider';

/// How many days ahead the widget gets, so it stays right across midnight
/// without the app running.
const _days = 7;

/// Tasks for the next few days as JSON for the home screen widget.
/// Overdue work counts as today, as it does on the Today tab.
String widgetPayload(List<Task> tasks, DateTime now) {
  final today = dateKey(now);
  final entries = <Map<String, Object>>[];
  for (var offset = 0; offset < _days; offset++) {
    final day = dateKey(addDays(now, offset));
    final onDay = tasks.where((t) {
      if (t.isOn(day)) return true;
      final overdue =
          offset == 0 && !t.isDone && (t.primaryDay?.compareTo(today) ?? 0) < 0;
      return overdue;
    }).toList()..sort((a, b) => a.isDone == b.isDone ? 0 : (a.isDone ? 1 : -1));
    for (final t in onDay) {
      entries.add({'d': day, 't': t.title, 'x': t.isDone});
    }
  }
  return jsonEncode(entries);
}

Future<void> _push(List<Task> tasks) async {
  try {
    await HomeWidget.saveWidgetData<String>(
      'widget_tasks',
      widgetPayload(tasks, DateTime.now()),
    );
    await HomeWidget.updateWidget(qualifiedAndroidName: _androidWidget);
  } on MissingPluginException {
    // No home screen here (tests, desktop).
  } on PlatformException {
    // The widget is a nicety; never break the app for it.
  }
}

/// Keeps the home screen widget in step with the task list. Watch it once.
final widgetSyncProvider = Provider<void>((ref) {
  ref.listen(tasksProvider, (_, next) {
    final tasks = next.value;
    if (tasks != null) unawaited(_push(tasks));
  }, fireImmediately: true);
});
