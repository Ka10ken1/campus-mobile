import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/skeleton.dart';
import '../data/models.dart';
import '../formatting.dart';
import 'log_study_sheet.dart';
import 'study_widgets.dart';

class PlanBanner extends StatelessWidget {
  const PlanBanner({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: scheme.onSecondaryContainer))),
        ],
      ),
    );
  }
}

class PlanStats extends StatelessWidget {
  const PlanStats({super.key, required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = plan.progress;
    final confidence = progress.confidence;

    final schedule = switch (progress.status) {
      ScheduleStatus.behind => ('${progress.daysBehind} ${progress.daysBehind == 1 ? 'day' : 'days'}', 'behind', scheme.tertiaryContainer, scheme.onTertiaryContainer),
      ScheduleStatus.notEnoughTime => (formatMinutes(progress.requiredMinutesPerDay ?? 0), 'needed a day', scheme.tertiaryContainer, scheme.onTertiaryContainer),
      ScheduleStatus.examPassed => ('Done', 'exam passed', scheme.secondaryContainer, scheme.onSecondaryContainer),
      ScheduleStatus.onTrack => ('On track', 'keep going', AppColors.mintContainer, AppColors.onMintContainer),
    };

    final tiles = plan.kind == StudyPlanKind.exam
        ? [
            ('${progress.daysLeft ?? 0}', 'days left', scheme.primaryContainer, scheme.onPrimaryContainer),
            ('${confidence.confident}/${confidence.total}', 'confident', AppColors.mintContainer, AppColors.onMintContainer),
            schedule,
          ]
        : [
            ('${progress.currentStreak}', 'day streak', scheme.secondaryContainer, scheme.onSecondaryContainer),
            ('${progress.sessionsThisWeek}/${progress.plannedSessionsThisWeek}', 'this week', scheme.primaryContainer, scheme.onPrimaryContainer),
            ('${confidence.confident}/${confidence.total}', 'confident', AppColors.mintContainer, AppColors.onMintContainer),
          ];

    return Row(
      children: [
        for (final (index, (value, caption, background, foreground)) in tiles.indexed) ...[
          if (index > 0) const SizedBox(width: 10),
          Expanded(child: StatTile(value: value, caption: caption, background: background, foreground: foreground)),
        ],
      ],
    );
  }
}

class TodayCard extends StatelessWidget {
  const TodayCard({super.key, required this.details});

  final StudyPlanDetails details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = details.today;
    final progress = details.plan.progress;
    final done = today.plannedMinutes > 0 && today.remainingMinutes == 0;

    final title = !progress.isStudyDay
        ? 'No study planned today'
        : done
            ? 'Done for today'
            : today.topics.isEmpty
                ? 'Today · ${formatMinutes(details.plan.minutesPerDay)}'
                : 'Today · ${formatMinutes(today.plannedMinutes)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: theme.textTheme.titleMedium?.copyWith(color: Colors.white))),
              if (today.includesCatchUp && !done)
                Text('Catch-up included', style: theme.textTheme.labelMedium?.copyWith(color: AppColors.sun, fontWeight: FontWeight.w700)),
            ],
          ),
          if (progress.isStudyDay && today.topics.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final topic in today.topics)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${topic.title} · ${formatMinutes(topic.minutes)}${topic.isReview ? ' · review' : ''}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
          ] else if (progress.isStudyDay && details.topics.isEmpty) ...[
            const SizedBox(height: 6),
            const Text('Add topics and this shows what to study each day.', style: TextStyle(color: Colors.white70)),
          ],
          if (progress.minutesToday > 0) ...[
            const SizedBox(height: 6),
            Text('${formatMinutes(progress.minutesToday)} logged today', style: const TextStyle(color: Colors.white70)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.sun, foregroundColor: AppColors.ink),
            onPressed: () => showLogStudySheet(context, details),
            child: Text(progress.isStudyDay && !done ? 'I studied today' : 'Log study time'),
          ),
        ],
      ),
    );
  }
}

class TopicRow extends StatelessWidget {
  const TopicRow({super.key, required this.plan, required this.topic, required this.index, required this.today});

  final StudyPlan plan;
  final StudyTopic topic;
  final int index;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final meta = [
      if (topic.questionCount > 0) '${topic.questionCount} ${topic.questionCount == 1 ? 'question' : 'questions'}',
      if (topic.attachments.isNotEmpty) '${topic.attachments.length} ${topic.attachments.length == 1 ? 'file' : 'files'}',
      lastStudiedLabel(topic.lastStudiedOn, today),
    ].join(' · ');

    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => context.push('/study/${plan.id}/topics/${topic.id}'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 10, 16, 10),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(
            children: [
              if (plan.isEditable)
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Icon(Icons.drag_indicator, color: scheme.onSurfaceVariant, semanticLabel: 'Reorder ${topic.title}'),
                  ),
                )
              else
                const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(topic.title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    Text(meta, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConfidenceChip(topic.confidence),
            ],
          ),
        ),
      ),
    );
  }
}

class PlanHeader extends StatelessWidget {
  const PlanHeader({super.key, required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reminder = plan.reminderTime;

    final subtitle = [
      formatWeekdays(plan.studyWeekdays),
      '${formatMinutes(plan.minutesPerDay)} a day',
      if (reminder != null) 'reminder ${reminder.$1.toString().padLeft(2, '0')}:${reminder.$2.toString().padLeft(2, '0')}',
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(alignment: Alignment.centerLeft, child: KindChip(plan)),
        const SizedBox(height: 6),
        Text(plan.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
        if (plan.notes case final notes?) ...[
          const SizedBox(height: 10),
          Text(notes),
        ],
        const SizedBox(height: 16),
        if (plan.isLocked)
          const PlanBanner(
            icon: Icons.lock_outline,
            text: 'This plan is read-only: you have more active plans than your tier includes. '
                'Archive or complete another plan to unlock it. You can still practice its questions.',
          )
        else if (!plan.isActive)
          PlanBanner(
            icon: Icons.inventory_2_outlined,
            text: plan.completedAt != null ? 'You completed this plan. Restore it to keep working on it.' : 'This plan is archived. Restore it to keep working on it.',
          ),
        if (plan.isLocked || !plan.isActive) const SizedBox(height: 16),
        PlanStats(plan: plan),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// The header from [preview] when the list passed one, with placeholders for today and the topics.
class PlanLoading extends StatelessWidget {
  const PlanLoading({super.key, required this.preview});

  final StudyPlan? preview;

  @override
  Widget build(BuildContext context) {
    final preview = this.preview;

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          if (preview != null)
            PlanHeader(plan: preview)
          else
            const Skeleton(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 72, height: 26, radius: 13),
                  SizedBox(height: 10),
                  SkeletonLine(widthFactor: 0.7, height: 24),
                  SizedBox(height: 10),
                  SkeletonLine(widthFactor: 0.55),
                  SizedBox(height: 20),
                  SkeletonCard(height: 84),
                ],
              ),
            ),
          const SizedBox(height: 4),
          const Skeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonCard(height: 132),
                SizedBox(height: 12),
                SkeletonLine(widthFactor: 0.3, height: 16),
                SizedBox(height: 14),
                SkeletonCard(height: 68),
                SkeletonCard(height: 68),
                SkeletonCard(height: 68),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
