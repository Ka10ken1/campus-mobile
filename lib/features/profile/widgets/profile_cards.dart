import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/models/user.dart';
import '../../../shared/widgets/brand.dart';
import '../data/study_progress.dart';

/// Shown until every item is done; each open item leads to the edit screen.
class FinishProfileCard extends StatelessWidget {
  const FinishProfileCard({super.key, required this.items});

  final List<ChecklistItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = items.where((item) => item.done).length;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text('Finish your profile', style: theme.textTheme.titleLarge?.copyWith(fontSize: 20))),
              Text(
                '$done of ${items.length}',
                style: theme.textTheme.labelLarge?.copyWith(color: AppColors.irisDeep),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: done / items.length,
                minHeight: 8,
                color: AppColors.iris,
                backgroundColor: scheme.outlineVariant,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Students find you in Discover by these details.',
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          for (final item in items) ...[
            Divider(height: 1, color: scheme.outlineVariant),
            item.done ? _DoneRow(label: item.label) : _TodoRow(label: item.label),
          ],
        ],
      ),
    );
  }
}

class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Semantics(
      label: '$label, done',
      excludeSemantics: true,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: AppColors.mintContainer, shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, size: 16, color: AppColors.onMintContainer),
            ),
            const SizedBox(width: 12),
            Text(label, style: TextStyle(color: muted, decoration: TextDecoration.lineThrough, decorationColor: muted)),
          ],
        ),
      ),
    );
  }
}

class _TodoRow extends StatelessWidget {
  const _TodoRow({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: () => context.push('/profile/edit'),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: scheme.outline, width: 2)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class AboutCard extends StatelessWidget {
  const AboutCard({super.key, required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          const SectionLabel('About'),
          if (user.bio case final bio?) Text(bio, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
          if (user.interests.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final interest in user.interests)
                  _Chip(
                    label: interest,
                    background: theme.colorScheme.secondaryContainer,
                    foreground: theme.colorScheme.onSecondaryContainer,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// What I can teach next to what I want to learn: the two sides Discover matches on.
class SkillSwapCard extends StatelessWidget {
  const SkillSwapCard({super.key, required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionLabel('Skill swap'),
          if (user.canTeach.isNotEmpty) ...[
            const SizedBox(height: 14),
            _SkillGroup(
              label: 'I can teach',
              icon: Icons.arrow_upward_rounded,
              skills: user.canTeach,
              background: AppColors.mintContainer,
              foreground: AppColors.onMintContainer,
            ),
          ],
          if (user.canTeach.isNotEmpty && user.wantsToLearn.isNotEmpty) ...[
            const SizedBox(height: 16),
            Divider(height: 1, color: scheme.outlineVariant),
          ],
          if (user.wantsToLearn.isNotEmpty) ...[
            const SizedBox(height: 14),
            _SkillGroup(
              label: 'I want to learn',
              icon: Icons.arrow_downward_rounded,
              skills: user.wantsToLearn,
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
            ),
          ],
        ],
      ),
    );
  }
}

class _SkillGroup extends StatelessWidget {
  const _SkillGroup({
    required this.label,
    required this.icon,
    required this.skills,
    required this.background,
    required this.foreground,
  });

  final String label;
  final IconData icon;
  final List<String> skills;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: background, shape: BoxShape.circle),
              child: Icon(icon, size: 16, color: foreground),
            ),
            const SizedBox(width: 8),
            Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 15)),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final skill in skills) _Chip(label: skill, background: background, foreground: foreground)],
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.background, required this.foreground});

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: foreground)),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: child,
    );
  }
}
