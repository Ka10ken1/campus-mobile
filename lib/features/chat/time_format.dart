String _twoDigits(int value) => value.toString().padLeft(2, '0');

/// "14:05", for a message bubble.
String formatTime(DateTime time) => '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

/// "14:05" today, then "Yesterday", then "27/10", for the chat list.
String formatChatListTime(DateTime time, {DateTime? now}) {
  final daysAgo = _daysAgo(time, now);

  if (daysAgo == 0) return formatTime(time);
  if (daysAgo == 1) return 'Yesterday';

  return '${_twoDigits(time.day)}/${_twoDigits(time.month)}';
}

/// "Today", "Yesterday" or "27/10/2026", for separators between days in a chat.
String formatDay(DateTime time, {DateTime? now}) {
  final daysAgo = _daysAgo(time, now);

  if (daysAgo == 0) return 'Today';
  if (daysAgo == 1) return 'Yesterday';

  return '${_twoDigits(time.day)}/${_twoDigits(time.month)}/${time.year}';
}

/// Whole calendar days between [time] and [now]. Compares the dates as UTC so a daylight-saving
/// change (a 23 or 25 hour day) can't make the difference come out a day short.
int _daysAgo(DateTime time, DateTime? now) {
  final today = now ?? DateTime.now();

  return DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(time.year, time.month, time.day)).inDays;
}
