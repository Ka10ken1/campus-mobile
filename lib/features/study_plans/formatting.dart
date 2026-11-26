import 'data/models.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

const _shortDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Fri, Dec 4".
String formatPlanDate(DateTime date) => '${_shortDays[date.weekday - 1]}, ${_months[date.month - 1]} ${date.day}';

String formatWeekdays(List<int> weekdays) => ([...weekdays]..sort()).map((x) => _shortDays[x - 1]).join(' · ');

String formatMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;

  if (hours == 0) return '$rest min';
  if (rest == 0) return '$hours h';

  return '$hours h $rest min';
}

/// When a topic was last studied, relative to [today].
String lastStudiedLabel(DateTime? date, DateTime today) {
  if (date == null) return 'not studied yet';

  final days = DateTime(today.year, today.month, today.day).difference(date).inDays;

  return switch (days) {
    <= 0 => 'studied today',
    1 => 'studied yesterday',
    < 7 => 'studied ${_shortDays[date.weekday - 1]}',
    _ => 'studied $days days ago',
  };
}

/// A one-line summary of where a plan stands.
String scheduleLabel(StudyPlan plan) {
  final progress = plan.progress;

  if (plan.isLocked) return 'Read-only on your current tier';
  if (!plan.isActive) return plan.completedAt != null ? 'Completed' : 'Archived';

  return switch (progress.status) {
    ScheduleStatus.examPassed => 'Exam day has passed',
    ScheduleStatus.notEnoughTime => 'Needs ${formatMinutes(progress.requiredMinutesPerDay ?? 0)} a day to finish',
    ScheduleStatus.behind => '${progress.daysBehind} ${progress.daysBehind == 1 ? 'day' : 'days'} behind',
    ScheduleStatus.onTrack => 'On track',
  };
}
