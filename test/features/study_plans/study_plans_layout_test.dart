import 'package:campus_mobile/features/service_tier/service_tier_providers.dart';
import 'package:campus_mobile/features/study_plans/data/models.dart';
import 'package:campus_mobile/features/study_plans/screens/plan_form_screen.dart';
import 'package:campus_mobile/features/study_plans/screens/study_plan_screen.dart';
import 'package:campus_mobile/features/study_plans/study_plans_providers.dart';
import 'package:campus_mobile/features/study_plans/screens/study_plans_screen.dart';
import 'package:campus_mobile/features/study_plans/screens/topic_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'study_plans_fixtures.dart';

const _longTitle = 'Advanced linear algebra and its applications in machine learning final exam';

void main() {
  final sizes = [const Size(320, 640), const Size(360, 740), const Size(411, 860)];
  final scales = [1.0, 1.3, 1.6];

  final screens = <String, Widget>{
    'plans': const StudyPlansScreen(),
    'plan': const StudyPlanScreen(planId: 'p1'),
    'topic': const TopicScreen(planId: 'p1', topicId: 't2'),
    'new plan': const PlanFormScreen(),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final size in sizes) {
      for (final scale in scales) {
        testWidgets('$name at ${size.width}w x$scale', (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final details = detailsJson()..['plan'] = planJson(title: _longTitle);

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                studyPlansProvider.overrideWith(
                  (ref, status) async => [
                    StudyPlan.fromJson(planJson(title: _longTitle)),
                    StudyPlan.fromJson(planJson(id: 'p2', kind: 'SelfPaced', isLocked: true, title: _longTitle)),
                  ],
                ),
                studyPlanProvider.overrideWith((ref, id) async => StudyPlanDetails.fromJson(details)),
                topicQuestionsProvider.overrideWith((ref, key) async => const <StudyQuestion>[]),
                serviceTierProvider.overrideWith((ref) async => null),
              ],
              child: MediaQuery(
                data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
                child: MaterialApp(home: screen),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
