import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/skeleton.dart';
import '../data/models.dart';
import '../study_plans_providers.dart';
import '../widgets/practice_summary.dart';
import '../widgets/question_card.dart';

class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key, required this.planId, required this.topicId});

  final String planId;
  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(studyPlanProvider(planId)).value;
    final questions = ref.watch(topicQuestionsProvider((planId, topicId)));
    final topic = details?.topics.where((x) => x.id == topicId).firstOrNull;

    if (details == null || topic == null || !questions.hasValue) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: questions.hasError
              ? Text(ApiException.from(questions.error!).message)
              : const SkeletonCards(count: 1, height: 260),
        ),
      );
    }

    return _Practice(plan: details.plan, topic: topic, questions: questions.requireValue);
  }
}

class _Practice extends ConsumerStatefulWidget {
  const _Practice({required this.plan, required this.topic, required this.questions});

  final StudyPlan plan;
  final StudyTopic topic;
  final List<StudyQuestion> questions;

  @override
  ConsumerState<_Practice> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<_Practice> {
  /// Fixed at the start, so reloads while practicing don't reshuffle the session.
  late final List<StudyQuestion> _questions = [...widget.questions];
  var _index = 0;
  var _correct = 0;
  var _finished = false;

  void _answered(bool correct) {
    setState(() {
      if (correct) _correct++;
    });
  }

  void _next() {
    setState(() {
      if (_index + 1 < _questions.length) {
        _index++;
      } else {
        _finished = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _questions.length;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(tooltip: 'Stop practicing', icon: const Icon(Icons.close), onPressed: () => context.pop()),
        title: _finished
            ? null
            : Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(value: (_index + 1) / total, minHeight: 8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('${_index + 1} / $total', style: Theme.of(context).textTheme.labelLarge),
                ],
              ),
      ),
      body: SafeArea(
        child: _finished
            ? PracticeSummary(plan: widget.plan, topic: widget.topic, correct: _correct, total: total)
            : QuestionCard(
                key: ValueKey(_questions[_index].id),
                plan: widget.plan,
                question: _questions[_index],
                isLast: _index + 1 == total,
                onAnswered: _answered,
                onNext: _next,
              ),
      ),
    );
  }
}
