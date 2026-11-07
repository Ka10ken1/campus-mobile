import '../chat/time_format.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

DateTime dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// Adds whole calendar days, keeping the time of day (unlike adding a Duration across daylight saving).
DateTime addDays(DateTime date, int days) => DateTime(date.year, date.month, date.day + days, date.hour, date.minute);

/// The Monday of the week containing [date], at local midnight.
DateTime startOfWeek(DateTime date) => DateTime(date.year, date.month, date.day - (date.weekday - 1));

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String weekdayName(DateTime date) => _weekdays[date.weekday - 1];

String weekdayShort(DateTime date) => weekdayName(date).substring(0, 3);

String monthName(DateTime date) => _months[date.month - 1];

String monthShort(DateTime date) => monthName(date).substring(0, 3);

/// "Tuesday, 12 November"
String formatLongDate(DateTime date) => '${weekdayName(date)}, ${date.day} ${monthName(date)}';

/// "Tue 12 Nov", or "Today" / "Tomorrow".
String formatShortDate(DateTime date, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final days = dateOnly(date).difference(dateOnly(today)).inDays;

  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';

  return '${weekdayShort(date)} ${date.day} ${monthShort(date)}';
}

/// "14:00 – 15:30"
String formatTimeRange(DateTime start, DateTime end) => '${formatTime(start)} – ${formatTime(end)}';

/// "in 25 min", "in 3 h" or "in 2 days"; null once it has started.
String? formatStartsIn(DateTime start, DateTime now) {
  final difference = start.difference(now);

  if (difference.isNegative) return null;
  if (difference.inMinutes < 1) return 'starting now';
  if (difference.inMinutes < 60) return 'in ${difference.inMinutes} min';
  if (difference.inHours < 24) return 'in ${difference.inHours} h';

  final days = difference.inDays;

  return 'in $days ${days == 1 ? 'day' : 'days'}';
}
