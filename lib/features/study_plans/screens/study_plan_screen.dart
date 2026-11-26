import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/skeleton.dart';
import '../data/models.dart';
import '../study_plan_actions.dart';
import '../study_plans_providers.dart';
import '../widgets/study_plan_sections.dart';
import '../widgets/topic_sheet.dart';

class StudyPlanScreen extends ConsumerWidget {
  const StudyPlanScreen({super.key, required this.planId, this.preview});

  final String planId;

  /// The plan as the list showed it, so its header appears while the details load.
  final StudyPlan? preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncSwitcher(
      value: ref.watch(studyPlanProvider(planId)),
      data: (details) => _PlanView(details: details),
      loading: () => PlanLoading(preview: preview),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(ApiException.from(error).message))),
      ),
    );
  }
}

class _PlanView extends ConsumerStatefulWidget {
  const _PlanView({required this.details});

  final StudyPlanDetails details;

  @override
  ConsumerState<_PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends ConsumerState<_PlanView> {
  /// The order shown while a reorder is being saved.
  List<StudyTopic>? _reordered;

  StudyPlan get _plan => widget.details.plan;

  @override
  void didUpdateWidget(covariant _PlanView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reordered = null;
  }

  Future<void> _changeStatus(Future<void> Function() action, String done) async {
    final ok = await runStudyAction(context, ref, action);

    if (ok && mounted) showInfoSnack(context, done);
  }

  Future<void> _delete() async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Delete this plan?',
      message: 'Its topics, questions, files and study log are deleted for good.',
      confirmLabel: 'Delete',
    );

    if (!confirmed || !mounted) return;

    final router = GoRouter.of(context);
    final ok = await runStudyAction(context, ref, () => ref.read(studyPlansRepositoryProvider).deletePlan(_plan.id));

    if (ok) router.pop();
  }

  Future<void> _reorder(int from, int to) async {
    final topics = [...(_reordered ?? widget.details.topics)];
    final moved = topics.removeAt(from);

    topics.insert(to, moved);
    setState(() => _reordered = topics);

    await runStudyAction(
      context,
      ref,
      () => ref.read(studyPlansRepositoryProvider).reorderTopics(_plan.id, topics.map((x) => x.id).toList()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final plan = _plan;
    final repository = ref.read(studyPlansRepositoryProvider);
    final topics = _reordered ?? widget.details.topics;
    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Plan options',
            itemBuilder: (_) => [
              if (plan.isEditable)
                menuItem(icon: Icons.edit_outlined, label: 'Edit plan', onTap: () => context.push('/study/${plan.id}/edit')),
              if (plan.isActive)
                menuItem(
                  icon: Icons.check_circle_outline,
                  label: 'Mark completed',
                  onTap: () => _changeStatus(() => repository.completePlan(plan.id), 'Plan completed'),
                ),
              if (plan.archivedAt == null)
                menuItem(
                  icon: Icons.archive_outlined,
                  label: 'Archive',
                  onTap: () => _changeStatus(() => repository.archivePlan(plan.id), 'Plan archived'),
                ),
              if (!plan.isActive)
                menuItem(
                  icon: Icons.unarchive_outlined,
                  label: 'Restore',
                  onTap: () => _changeStatus(() => repository.restorePlan(plan.id), 'Plan restored'),
                ),
              menuItem(icon: Icons.delete_outline, label: 'Delete', destructive: true, onTap: _delete),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(studyPlanProvider(plan.id).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            PlanHeader(plan: plan),
            if (plan.isEditable) ...[
              TodayCard(details: widget.details),
              const SizedBox(height: 24),
            ],
            Row(
              children: [
                Expanded(child: Text('Topics', style: theme.textTheme.titleLarge)),
                if (plan.isEditable)
                  TextButton.icon(
                    onPressed: () => showTopicSheet(context, planId: plan.id),
                    icon: const Icon(Icons.add),
                    label: const Text('Add topic'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (topics.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Add the topics you need to cover, like the chapters of a course. Today\'s plan is built from them.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: ReorderableListView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    onReorderItem: plan.isEditable ? _reorder : (_, _) {},
                    children: [
                      for (final (index, topic) in topics.indexed)
                        TopicRow(
                          key: ValueKey(topic.id),
                          plan: plan,
                          topic: topic,
                          index: index,
                          today: plan.progress.today,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
