import 'package:flutter/material.dart';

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

int _daysAgo(DateTime time, DateTime? now) =>
    DateUtils.dateOnly(now ?? DateTime.now()).difference(DateUtils.dateOnly(time)).inDays;
