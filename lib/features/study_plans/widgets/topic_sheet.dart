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

const _estimates = [30, 60, 90, 120, 180, 300];

/// Adds a topic to [planId], or edits [topic]. Returns true when something was saved.
Future<bool> showTopicSheet(BuildContext context, {required String planId, StudyTopic? topic}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _TopicSheet(planId: planId, topic: topic),
  );

  return saved == true;
}

class _TopicSheet extends ConsumerStatefulWidget {
  const _TopicSheet({required this.planId, this.topic});

  final String planId;
  final StudyTopic? topic;

  @override
  ConsumerState<_TopicSheet> createState() => _TopicSheetState();
}

class _TopicSheetState extends ConsumerState<_TopicSheet> with AsyncActionState<_TopicSheet> {
  late final TextEditingController _title = TextEditingController(text: widget.topic?.title);
  late final TextEditingController _notes = TextEditingController(text: widget.topic?.notes);
  late int? _estimate = widget.topic?.estimatedMinutes;

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();

    if (title.isEmpty) return showError('Give the topic a title.');

    final navigator = Navigator.of(context);

    await runAction(() async {
      final repository = ref.read(studyPlansRepositoryProvider);
      final topic = widget.topic;
      final input = TopicInput(
        title: title,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        confidence: topic?.confidence,
        estimatedMinutes: _estimate,
      );

      try {
        if (topic == null) {
          await repository.createTopic(widget.planId, input);
        } else {
          await repository.updateTopic(widget.planId, topic.id, input);
        }
      } catch (e) {
        if (showServiceTierLimit(navigator, e)) return;

        rethrow;
      }

      refreshStudyPlans(ref);

      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estimates = {..._estimates, ?_estimate}.toList()..sort();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.topic == null ? 'Add topic' : 'Edit topic', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            if (error != null) ...[ErrorBanner(message: error!), const SizedBox(height: 12)],
            TextField(
              controller: _title,
              autofocus: widget.topic == null,
              maxLength: 200,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Topic', hintText: 'Eigenvalues', counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              maxLength: 2000,
              enabled: !busy,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notes (optional)', counterText: ''),
            ),
            const SizedBox(height: 16),
            const SectionLabel('How long will it take?'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Not sure'),
                  selected: _estimate == null,
                  onSelected: busy ? null : (_) => setState(() => _estimate = null),
                ),
                for (final minutes in estimates)
                  ChoiceChip(
                    label: Text(formatMinutes(minutes)),
                    selected: _estimate == minutes,
                    onSelected: busy ? null : (_) => setState(() => _estimate = minutes),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : _save,
              child: busy ? const ButtonSpinner() : Text(widget.topic == null ? 'Add topic' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
