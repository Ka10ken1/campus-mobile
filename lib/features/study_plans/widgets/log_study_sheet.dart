import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../data/models.dart';
import '../data/study_plans_repository.dart';
import '../formatting.dart';
import '../study_plans_providers.dart';
import 'study_widgets.dart';

/// Logs study time on [details]' plan, then asks how well each covered topic is known now.
Future<void> showLogStudySheet(BuildContext context, StudyPlanDetails details) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => _LogStudySheet(details: details),
);

class _LogStudySheet extends ConsumerStatefulWidget {
  const _LogStudySheet({required this.details});

  final StudyPlanDetails details;

  @override
  ConsumerState<_LogStudySheet> createState() => _LogStudySheetState();
}

class _LogStudySheetState extends ConsumerState<_LogStudySheet> with AsyncActionState<_LogStudySheet> {
  late DateTime _day = widget.details.plan.progress.today;
  late int _minutes = widget.details.today.remainingMinutes > 0
      ? widget.details.today.remainingMinutes
      : widget.details.plan.minutesPerDay;
  late final Set<String> _topicIds = widget.details.today.topics.map((x) => x.topicId).toSet();

  /// Set once the time is saved: the topics to rate, with the confidence picked so far.
  Map<String, TopicConfidence>? _ratings;

  DateTime get _today => widget.details.plan.progress.today;

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: _today.subtract(const Duration(days: 365)),
      lastDate: _today,
    );

    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _save() async {
    final navigator = Navigator.of(context);

    await runAction(() async {
      try {
        await ref
            .read(studyPlansRepositoryProvider)
            .logStudy(widget.details.plan.id, studiedOn: _day, minutes: _minutes, topicIds: _topicIds.toList());
      } catch (e) {
        if (showServiceTierLimit(navigator, e)) return;

        rethrow;
      }

      refreshStudyPlans(ref);

      if (!mounted) return;

      if (_topicIds.isEmpty) {
        Navigator.pop(context);
        return;
      }

      setState(() => _ratings = {
        for (final topic in widget.details.topics.where((x) => _topicIds.contains(x.id))) topic.id: topic.confidence,
      });
    });
  }

  Future<void> _saveRatings() async {
    final ratings = _ratings!;

    await runAction(() async {
      final repository = ref.read(studyPlansRepositoryProvider);

      for (final topic in widget.details.topics.where((x) => ratings.containsKey(x.id))) {
        final confidence = ratings[topic.id]!;

        if (confidence == topic.confidence) continue;

        await repository.updateTopic(
          widget.details.plan.id,
          topic.id,
          TopicInput(title: topic.title, notes: topic.notes, confidence: confidence, estimatedMinutes: topic.estimatedMinutes),
        );
      }

      refreshStudyPlans(ref);

      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratings = _ratings;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ratings == null ? 'Log study time' : 'How well do you know them now?', style: theme.textTheme.titleLarge),
            Text(widget.details.plan.title, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            if (error != null) ...[ErrorBanner(message: error!), const SizedBox(height: 12)],
            ...ratings == null ? _logFields(theme) : _ratingFields(theme, ratings),
          ],
        ),
      ),
    );
  }

  List<Widget> _logFields(ThemeData theme) {
    final yesterday = _today.subtract(const Duration(days: 1));
    final picked = !DateUtils.isSameDay(_day, _today) && !DateUtils.isSameDay(_day, yesterday);

    return [
      const SectionLabel('When'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(label: const Text('Today'), selected: DateUtils.isSameDay(_day, _today), onSelected: (_) => setState(() => _day = _today)),
          ChoiceChip(label: const Text('Yesterday'), selected: DateUtils.isSameDay(_day, yesterday), onSelected: (_) => setState(() => _day = yesterday)),
          ChoiceChip(label: Text(picked ? formatPlanDate(_day) : 'Pick a day'), selected: picked, onSelected: (_) => _pickDay()),
        ],
      ),
      const SizedBox(height: 20),
      const SectionLabel('How long'),
      const SizedBox(height: 10),
      Row(
        children: [
          IconButton.outlined(
            tooltip: '15 minutes less',
            onPressed: _minutes > 15 ? () => setState(() => _minutes -= 15) : null,
            icon: const Icon(Icons.remove),
          ),
          Expanded(child: Text(formatMinutes(_minutes), textAlign: TextAlign.center, style: theme.textTheme.headlineSmall)),
          IconButton.outlined(
            tooltip: '15 minutes more',
            onPressed: _minutes < 1440 ? () => setState(() => _minutes += 15) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (widget.details.topics.isNotEmpty) ...[
        const SectionLabel('What you covered'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final topic in widget.details.topics)
              FilterChip(
                label: Text(topic.title),
                selected: _topicIds.contains(topic.id),
                onSelected: (on) => setState(() => on ? _topicIds.add(topic.id) : _topicIds.remove(topic.id)),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      FilledButton(onPressed: busy ? null : _save, child: busy ? const ButtonSpinner() : const Text('Save')),
    ];
  }

  List<Widget> _ratingFields(ThemeData theme, Map<String, TopicConfidence> ratings) => [
    for (final topic in widget.details.topics.where((x) => ratings.containsKey(x.id))) ...[
      Text(topic.title, style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      ConfidencePicker(
        value: ratings[topic.id]!,
        onChanged: busy ? null : (value) => setState(() => ratings[topic.id] = value),
      ),
      const SizedBox(height: 16),
    ],
    FilledButton(onPressed: busy ? null : _saveRatings, child: busy ? const ButtonSpinner() : const Text('Done')),
    TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Skip')),
  ];
}
