import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../service_tier/data/models.dart';
import '../../service_tier/service_tier_providers.dart';
import '../data/models.dart';
import '../formatting.dart';
import '../study_plans_providers.dart';
import '../widgets/study_widgets.dart';

class StudyPlansScreen extends ConsumerStatefulWidget {
  const StudyPlansScreen({super.key});

  @override
  ConsumerState<StudyPlansScreen> createState() => _StudyPlansScreenState();
}

class _StudyPlansScreenState extends ConsumerState<StudyPlansScreen> {
  var _status = StudyPlanStatus.active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plans = ref.watch(studyPlansProvider(_status));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        // Every tab stays alive in the shell, so a shared default hero tag would clash on the next push.
        heroTag: null,
        onPressed: () => context.push('/study/new'),
        icon: const Icon(Icons.add),
        label: const Text('New plan'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.refresh(studyPlansProvider(_status).future),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 96),
            children: [
              Text('Study', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  for (final status in StudyPlanStatus.values)
                    ChoiceChip(
                      label: Text(status.label),
                      selected: _status == status,
                      onSelected: (_) => setState(() => _status = status),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              ...plans.when(
                data: (items) => items.isEmpty
                    ? [_EmptyState(status: _status)]
                    : [
                        for (final plan in items) ...[_PlanCard(plan: plan), const SizedBox(height: 14)],
                        if (_status == StudyPlanStatus.active) const _TierNote(),
                      ],
                loading: () => [
                  const Skeleton(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [SkeletonCard(height: 150), SizedBox(height: 2), SkeletonCard(height: 150), SizedBox(height: 2), SkeletonCard(height: 150)],
                    ),
                  ),
                ],
                error: (error, _) => [
                  Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(ApiException.from(error).message))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan});

  final StudyPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = plan.progress;
    final exam = plan.kind == StudyPlanKind.exam;

    final (badgeValue, badgeCaption, badgeBackground, badgeForeground) = exam
        ? ('${progress.daysLeft ?? 0}', 'days left', scheme.primaryContainer, scheme.onPrimaryContainer)
        : ('${progress.currentStreak}', 'day streak', scheme.secondaryContainer, scheme.onSecondaryContainer);

    final detail = exam
        ? '${progress.confidence.confident} of ${progress.confidence.total} topics confident'
        : 'This week: ${progress.sessionsThisWeek} of ${progress.plannedSessionsThisWeek} sessions';

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: scheme.outlineVariant)),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push('/study/${plan.id}', extra: plan),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            KindChip(plan),
                            if (plan.isLocked) ...[
                              const SizedBox(width: 6),
                              Icon(Icons.lock_outline, size: 18, color: scheme.onSurfaceVariant, semanticLabel: 'Read-only'),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(plan.title, style: theme.textTheme.titleLarge),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    decoration: BoxDecoration(color: badgeBackground, borderRadius: BorderRadius.circular(18)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(badgeValue, style: theme.textTheme.titleLarge?.copyWith(color: badgeForeground, height: 1)),
                        Text(badgeCaption, style: theme.textTheme.labelSmall?.copyWith(color: badgeForeground, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 2,
                children: [
                  Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  Text(scheduleLabel(plan), style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 6),
              ConfidenceBar(progress.confidence),
            ],
          ),
        ),
      ),
    );
  }
}

class _TierNote extends ConsumerWidget {
  const _TierNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tier = ref.watch(serviceTierProvider).value;
    final allowance = tier?.features[Features.activeStudyPlans];
    final limit = allowance == null ? null : (allowance.isEnabled ? allowance.limit : 0);

    if (tier == null || limit == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
      child: Text(
        '${tier.name} includes $limit active ${limit == 1 ? 'plan' : 'plans'}. Archive or complete one to start another.',
        style: TextStyle(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.status});

  final StudyPlanStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final (title, body) = switch (status) {
      StudyPlanStatus.all || StudyPlanStatus.active => (
        'No study plans yet',
        'Plan for an exam, or set a weekly rhythm for something you\'re learning.',
      ),
      StudyPlanStatus.completed => ('Nothing completed yet', 'Plans you finish show up here.'),
      StudyPlanStatus.archived => ('Nothing archived', 'Archived plans keep everything and can be restored.'),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          const Icon(Icons.menu_book_outlined, size: 48, color: AppColors.iris),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
