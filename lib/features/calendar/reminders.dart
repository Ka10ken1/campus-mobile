/// Reminder choices offered when adding an event, in minutes before it starts.
const reminderPresets = [0, 5, 15, 30, 60, 24 * 60];

/// All-day events start at midnight, so their reminders go out at 9:00: on the day, or one or two days before.
/// Negative minutes mean after midnight, e.g. -540 is 9:00 on the day itself.
const allDayReminderPresets = [-9 * 60, 15 * 60, 39 * 60];

/// "At start time", "15 min before", "1 h before" or "1 day before".
/// For all-day events: "On the day at 9:00" or "1 day before at 9:00".
String formatReminder(int minutes, {bool allDay = false}) {
  if (allDay) {
    final daysBefore = minutes <= 0 ? 0 : (minutes + 24 * 60 - 1) ~/ (24 * 60);
    final atMinute = daysBefore * 24 * 60 - minutes;
    final time = '${atMinute ~/ 60}:${(atMinute % 60).toString().padLeft(2, '0')}';

    if (daysBefore == 0) return 'On the day at $time';

    return '$daysBefore ${daysBefore == 1 ? 'day' : 'days'} before at $time';
  }

  if (minutes == 0) return 'At start time';
  if (minutes % (24 * 60) == 0) {
    final days = minutes ~/ (24 * 60);

    return '$days ${days == 1 ? 'day' : 'days'} before';
  }
  if (minutes % 60 == 0) return '${minutes ~/ 60} h before';

  return '$minutes min before';
}
