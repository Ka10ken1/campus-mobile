import 'package:campus_mobile/features/service_tier/service_tier_providers.dart';
import 'package:campus_mobile/features/study_plans/data/models.dart';
import 'package:campus_mobile/features/study_plans/data/study_plans_repository.dart';
import 'package:campus_mobile/features/study_plans/formatting.dart';
import 'package:campus_mobile/features/study_plans/screens/study_plan_screen.dart';
import 'package:campus_mobile/features/study_plans/screens/study_plans_screen.dart';
import 'package:campus_mobile/features/study_plans/study_plans_providers.dart';
import 'package:campus_mobile/features/study_plans/widgets/study_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'study_plans_fixtures.dart';

void main() {
  test('A plan is read from the API with its progress and local study days', () {
    final plan = StudyPlan.fromJson(planJson());

    expect(plan.kind, StudyPlanKind.exam);
    expect(plan.examDate, DateTime(2026, 12, 4));
    expect(plan.studyWeekdays, [1, 3, 5]);
    expect(plan.reminderTime, (19, 0));
    expect(plan.progress.status, ScheduleStatus.behind);
    expect(plan.progress.confidence.total, 4);
    expect(plan.isEditable, isTrue);
    expect(StudyPlan.fromJson(planJson(isLocked: true)).isEditable, isFalse);
    expect(StudyPlan.fromJson(planJson(completedAt: '2026-11-18T10:00:00Z')).isActive, isFalse);
  });

  test('A plan is sent to the API with day names, a plain date and a 24-hour reminder', () {
    final json = const PlanInput(
      kind: StudyPlanKind.exam,
      title: 'Exam',
      examDate: null,
      studyWeekdays: [1, 7],
      minutesPerDay: 45,
      timeZoneId: 'UTC',
      reminderTime: (7, 5),
    ).toJson();

    expect(json['studyWeekdays'], ['Monday', 'Sunday']);
    expect(json['reminderTime'], '07:05');
    expect(formatApiDate(DateTime(2026, 3, 9)), '2026-03-09');
  });

  test('Schedule and time labels read naturally', () {
    expect(formatMinutes(45), '45 min');
    expect(formatMinutes(120), '2 h');
    expect(formatMinutes(90), '1 h 30 min');
    expect(formatWeekdays([5, 1, 3]), 'Mon · Wed · Fri');
    expect(scheduleLabel(StudyPlan.fromJson(planJson())), '1 day behind');
    expect(scheduleLabel(StudyPlan.fromJson(planJson(status: 'NotEnoughTime'))), 'Needs 43 min a day to finish');
    expect(scheduleLabel(StudyPlan.fromJson(planJson(isLocked: true))), 'Read-only on your current tier');
    expect(lastStudiedLabel(null, DateTime(2026, 11, 18)), 'not studied yet');
    expect(lastStudiedLabel(DateTime(2026, 11, 17), DateTime(2026, 11, 18)), 'studied yesterday');
    expect(lastStudiedLabel(DateTime(2026, 11, 1), DateTime(2026, 11, 18)), 'studied 17 days ago');
  });

  testWidgets('The Study tab shows exam and self-paced plans with their own badges', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyPlansProvider.overrideWith(
            (ref, status) async => [StudyPlan.fromJson(planJson()), StudyPlan.fromJson(planJson(id: 'p2', kind: 'SelfPaced'))],
          ),
          serviceTierProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(home: StudyPlansScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Linear Algebra final'), findsOneWidget);
    expect(find.text('days left'), findsOneWidget);
    expect(find.text('Learn Python'), findsOneWidget);
    expect(find.text('day streak'), findsOneWidget);
    expect(find.text('This week: 1 of 3 sessions'), findsOneWidget);
    expect(find.text('New plan'), findsOneWidget);
  });

  testWidgets('A plan shows what to study today and its topics', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyPlanProvider.overrideWith((ref, id) async => StudyPlanDetails.fromJson(detailsJson()))],
        child: const MaterialApp(home: StudyPlanScreen(planId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Today · 1 h'), findsOneWidget);
    expect(find.text('Eigenvalues · 35 min'), findsOneWidget);
    expect(find.text('I studied today'), findsOneWidget);
    expect(find.text('Determinants'), findsOneWidget);
    expect(find.text('8 questions · studied Mon'), findsOneWidget);
    expect(find.text('1 file · not studied yet'), findsOneWidget);
    expect(find.text('Add topic'), findsOneWidget);
  });

  testWidgets('A locked plan explains why and offers no changes', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyPlanProvider.overrideWith((ref, id) async => StudyPlanDetails.fromJson(detailsJson(isLocked: true)))],
        child: const MaterialApp(home: StudyPlanScreen(planId: 'p1')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('This plan is read-only'), findsOneWidget);
    expect(find.text('I studied today'), findsNothing);
    expect(find.text('Add topic'), findsNothing);
    expect(find.byIcon(Icons.drag_indicator), findsNothing);
    expect(find.byType(ConfidenceChip), findsNWidgets(2));
  });
}
