import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/brand.dart';
import '../data/models.dart';
import '../data/study_plans_repository.dart';
import '../study_plan_actions.dart';
import '../study_plans_providers.dart';
import 'study_widgets.dart';

class PracticeSummary extends ConsumerStatefulWidget {
  const PracticeSummary({super.key, required this.plan, required this.topic, required this.correct, required this.total});

  final StudyPlan plan;
  final StudyTopic topic;
  final int correct;
  final int total;

  @override
  ConsumerState<PracticeSummary> createState() => _SummaryState();
}

class _SummaryState extends ConsumerState<PracticeSummary> {
  late var _confidence = widget.topic.confidence;
  var _busy = false;

  Future<void> _done() async {
    final topic = widget.topic;

    if (_confidence == topic.confidence || !widget.plan.isEditable) {
      refreshStudyPlans(ref);
      context.pop();
      return;
    }

    setState(() => _busy = true);

    final router = GoRouter.of(context);
    final ok = await runStudyAction(
      context,
      ref,
      () => ref.read(studyPlansRepositoryProvider).updateTopic(
        widget.plan.id,
        topic.id,
        TopicInput(title: topic.title, notes: topic.notes, confidence: _confidence, estimatedMinutes: topic.estimatedMinutes),
      ),
    );

    if (ok) {
      router.pop();
    } else if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 24),
        Text('${widget.correct} of ${widget.total} correct', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(widget.topic.title, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 32),
        if (widget.plan.isEditable) ...[
          Text('How well do you know it now?', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          ConfidencePicker(value: _confidence, onChanged: _busy ? null : (value) => setState(() => _confidence = value)),
          const SizedBox(height: 24),
        ],
        FilledButton(onPressed: _busy ? null : _done, child: _busy ? const ButtonSpinner() : const Text('Done')),
      ],
    );
  }
}
