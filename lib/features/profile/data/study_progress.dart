import '../../../shared/models/enrollment.dart';
import '../../../shared/models/user.dart';

/// How far through their degree a student is, for the bar on their student card.
class StudyProgress {
  const StudyProgress({required this.fraction, required this.year, required this.years});

  /// From 0 at the start of the first academic year to 1 at graduation.
  final double fraction;
  final int year;
  final int years;

  /// Academic years run from September to July. Null when no graduation year is set.
  static StudyProgress? of(Enrollment enrollment, DateTime now) {
    final graduation = enrollment.expectedGraduationYear;

    if (graduation == null || graduation <= enrollment.startYear) return null;

    final start = DateTime(enrollment.startYear, 9);
    final end = DateTime(graduation, 7);
    final years = graduation - enrollment.startYear;
    final elapsed = now.difference(start).inMinutes / end.difference(start).inMinutes;
    final year = now.year - enrollment.startYear + (now.month >= 9 ? 1 : 0);

    return StudyProgress(
      fraction: elapsed.clamp(0.0, 1.0),
      year: year.clamp(1, years),
      years: years,
    );
  }
}

class ChecklistItem {
  const ChecklistItem(this.label, {required this.done});

  final String label;
  final bool done;
}

/// What makes a profile findable in Discover, in the order worth doing it.
List<ChecklistItem> profileChecklist(UserInfo user) => [
      ChecklistItem('Verify your university email', done: user.isStudent),
      ChecklistItem('Add your studies', done: user.currentEnrollment != null),
      ChecklistItem('Add a photo', done: user.avatarUrl != null),
      ChecklistItem('Write a short bio', done: user.bio?.trim().isNotEmpty ?? false),
      ChecklistItem('Add your interests', done: user.interests.isNotEmpty),
      ChecklistItem('Skills you can teach', done: user.canTeach.isNotEmpty),
      ChecklistItem('Skills you want to learn', done: user.wantsToLearn.isNotEmpty),
    ];
