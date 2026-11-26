import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../../core/providers.dart';
import 'data/models.dart';
import 'data/study_plans_repository.dart';

final studyPlansRepositoryProvider = Provider<StudyPlansRepository>(
  (ref) => StudyPlansRepository(ref.watch(apiClientProvider)),
);

final studyPlansProvider = FutureProvider.autoDispose.family<List<StudyPlan>, StudyPlanStatus>(
  (ref, status) => ref.watch(studyPlansRepositoryProvider).getPlans(status),
);

final studyPlanProvider = FutureProvider.autoDispose.family<StudyPlanDetails, String>(
  (ref, id) => ref.watch(studyPlansRepositoryProvider).getPlan(id),
);

final topicQuestionsProvider = FutureProvider.autoDispose.family<List<StudyQuestion>, (String, String)>(
  (ref, key) => ref.watch(studyPlansRepositoryProvider).getQuestions(key.$1, key.$2),
);

/// The device's IANA time zone, which plans use for "today" and reminders.
final deviceTimeZoneProvider = FutureProvider<String>((ref) async {
  try {
    return (await FlutterTimezone.getLocalTimezone()).identifier;
  } catch (_) {
    return 'UTC';
  }
});

/// Reloads plan lists and details after a change; progress shows up in both.
void refreshStudyPlans(WidgetRef ref) {
  ref.invalidate(studyPlansProvider);
  ref.invalidate(studyPlanProvider);
  ref.invalidate(topicQuestionsProvider);
}

/// [refreshStudyPlans] from a provider, e.g. after a background upload finishes.
void refreshStudyPlansFrom(Ref ref) {
  ref.invalidate(studyPlansProvider);
  ref.invalidate(studyPlanProvider);
  ref.invalidate(topicQuestionsProvider);
}
