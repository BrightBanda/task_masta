import 'package:intl/intl.dart';

/// Date-only values are stored as `YYYY-MM-DD` strings so that time zones can
/// never move a task to another day.
String dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

DateTime parseDateKey(String key) => DateTime.parse(key);

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Calendar arithmetic that stays correct across daylight saving changes.
DateTime addDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

DateTime startOfWeek(DateTime date) => addDays(date, 1 - date.weekday);

String relativeDay(String key, DateTime now) {
  final date = parseDateKey(key);
  final days = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    -1 => 'Yesterday',
    > 1 && <= 7 => 'In $days days',
    < -1 && >= -7 => '${-days} days ago',
    _ => DateFormat('d MMM yyyy').format(date),
  };
}
