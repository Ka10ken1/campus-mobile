import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/files/uploads.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/upload_tile.dart';
import '../data/models.dart';
import '../data/study_plans_repository.dart';
import '../formatting.dart';
import '../study_plan_actions.dart';
import '../study_plans_providers.dart';
import '../widgets/file_picking.dart';
import '../widgets/study_widgets.dart';
import '../widgets/topic_sheet.dart';

class TopicScreen extends ConsumerWidget {
  const TopicScreen({super.key, required this.planId, required this.topicId});

  final String planId;
  final String topicId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(studyPlanProvider(planId)).when(
      data: (details) {
        final topic = details.topics.where((x) => x.id == topicId).firstOrNull;

        if (topic == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('This topic was deleted.')));
        }

        return _TopicView(plan: details.plan, topic: topic);
      },
      loading: () => Scaffold(appBar: AppBar(), body: const SkeletonCards(count: 4, height: 72)),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(ApiException.from(error).message))),
      ),
    );
  }
}

class _TopicView extends ConsumerWidget {
  const _TopicView({required this.plan, required this.topic});

  final StudyPlan plan;
  final StudyTopic topic;

  Future<void> _setConfidence(BuildContext context, WidgetRef ref, TopicConfidence confidence) => runStudyAction(
    context,
    ref,
    () => ref.read(studyPlansRepositoryProvider).updateTopic(
      plan.id,
      topic.id,
      TopicInput(title: topic.title, notes: topic.notes, confidence: confidence, estimatedMinutes: topic.estimatedMinutes),
    ),
  );

  /// Picks a file and uploads it in the background; it's attached to the topic when done.
  Future<void> _addFile(BuildContext context, WidgetRef ref) async {
    final file = await pickStudyFile(context, ref);

    if (file != null) uploadTopicFile(ref, file, planId: plan.id, topicId: topic.id);
  }

  Future<void> _removeFile(BuildContext context, WidgetRef ref, TopicAttachment attachment) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Remove this file?',
      message: '${attachment.file.fileName ?? 'The file'} is deleted from the topic.',
      confirmLabel: 'Remove',
    );

    if (!confirmed || !context.mounted) return;

    await runStudyAction(context, ref, () => ref.read(studyPlansRepositoryProvider).deleteAttachment(plan.id, topic.id, attachment.id));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Delete ${topic.title}?',
      message: 'Its questions, practice history and files are deleted too.',
      confirmLabel: 'Delete',
    );

    if (!confirmed || !context.mounted) return;

    final router = GoRouter.of(context);
    final ok = await runStudyAction(context, ref, () => ref.read(studyPlansRepositoryProvider).deleteTopic(plan.id, topic.id));

    if (ok) router.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final editable = plan.isEditable;
    final questions = ref.watch(topicQuestionsProvider((plan.id, topic.id)));
    final questionCount = questions.value?.length ?? topic.questionCount;
    final uploads = ref.watch(uploadsProvider.select(
      (uploads) => uploads.where((upload) => upload.tag == topicUploadTag(topic.id)).toList(),
    ));

    final subtitle = [
      if (topic.estimatedMinutes case final minutes?) 'About ${formatMinutes(minutes)}',
      lastStudiedLabel(topic.lastStudiedOn, plan.progress.today),
    ].join(' · ');

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (editable)
            PopupMenuButton<void>(
              tooltip: 'Topic options',
              itemBuilder: (_) => [
                menuItem(icon: Icons.edit_outlined, label: 'Edit topic', onTap: () => showTopicSheet(context, planId: plan.id, topic: topic)),
                menuItem(icon: Icons.delete_outline, label: 'Delete topic', destructive: true, onTap: () => _delete(context, ref)),
              ],
            ),
        ],
      ),
      bottomNavigationBar: questionCount == 0 || !plan.isActive
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: FilledButton.icon(
                  onPressed: () => context.push('/study/${plan.id}/topics/${topic.id}/practice'),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text('Practice $questionCount ${questionCount == 1 ? 'question' : 'questions'}'),
                ),
              ),
            ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(topicQuestionsProvider((plan.id, topic.id)));
          ref.invalidate(studyPlanProvider(plan.id));
          await ref.read(studyPlanProvider(plan.id).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text(plan.title, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(topic.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 20),
            Text('How well do you know it?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            ConfidencePicker(
              value: topic.confidence,
              onChanged: editable ? (value) => _setConfidence(context, ref, value) : null,
            ),
            if (topic.notes case final notes?) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(notes),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text('Files', style: theme.textTheme.titleLarge)),
                if (editable)
                  TextButton.icon(onPressed: () => _addFile(context, ref), icon: const Icon(Icons.add), label: const Text('Add file')),
              ],
            ),
            const SizedBox(height: 8),
            if (topic.attachments.isEmpty && uploads.isEmpty)
              Text('Slides, notes or photos of the board.', style: TextStyle(color: scheme.onSurfaceVariant))
            else ...[
              for (final attachment in topic.attachments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: StudyFileTile(
                    file: attachment.file,
                    onRemove: editable ? () => _removeFile(context, ref, attachment) : null,
                  ),
                ),
              for (final upload in uploads)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: UploadTile(upload: upload)),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text('Questions', style: theme.textTheme.titleLarge)),
                if (editable)
                  TextButton.icon(
                    onPressed: () => context.push('/study/${plan.id}/topics/${topic.id}/questions/new'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add question'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...questions.when(
              data: (items) => items.isEmpty
                  ? [Text('Write questions to test yourself, then practice them before the exam.', style: TextStyle(color: scheme.onSurfaceVariant))]
                  : [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            for (final question in items)
                              _QuestionRow(
                                question: question,
                                onTap: editable
                                    ? () => context.push('/study/${plan.id}/topics/${topic.id}/questions/${question.id}/edit')
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    ],
              loading: () => [
                const Skeleton(
                  child: Column(children: [SkeletonCard(height: 72), SkeletonCard(height: 72), SkeletonCard(height: 72)]),
                ),
              ],
              error: (error, _) => [Text(ApiException.from(error).message)],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuestionRow extends StatelessWidget {
  const _QuestionRow({required this.question, required this.onTap});

  final StudyQuestion question;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final (score, color) = question.attemptCount == 0
        ? ('New', scheme.onSurfaceVariant)
        : (
            '${question.correctAttemptCount}/${question.attemptCount}',
            question.lastAttemptCorrect == true ? AppColors.onMintContainer : AppColors.danger,
          );

    return ListTile(
      onTap: onTap,
      title: Text(question.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(question.type.label),
      trailing: Text(score, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
    );
  }
}
