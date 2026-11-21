import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import '../connections/connections_providers.dart';
import '../discover/models.dart' show ProfilePreview;
import '../onboarding/models.dart';
import 'profile_progress.dart';
import 'user_info.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const Scaffold(body: SkeletonCards(count: 4, height: 120));

    final checklist = profileChecklist(user);
    final incomplete = checklist.any((item) => !item.done);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Profile', style: Theme.of(context).textTheme.headlineMedium)),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: () => context.push('/profile/settings'),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.ink,
                            fixedSize: const Size(44, 44),
                            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                          ),
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      ],
                    ),
                    _StudentCard(user: user),
                    if (incomplete) _FinishProfileCard(items: checklist),
                    const _NetworkStats(),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => context.push('/profile/edit'),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit profile'),
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/discover/${user.id}',
                              extra: ProfilePreview(displayName: user.displayName, avatarUrl: user.avatarUrl),
                            ),
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: const Text('View as others'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50),
                              foregroundColor: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (user.bio != null || user.interests.isNotEmpty) _AboutCard(user: user),
                    if (user.canTeach.isNotEmpty || user.wantsToLearn.isNotEmpty) _SkillSwapCard(user: user),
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

/// Who I am, like a student ID: photo, name, studies and how far through them I am.
class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enrollment = user.currentEnrollment;
    final onCard = theme.textTheme.bodyMedium?.copyWith(color: Colors.white);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: ColoredBox(
        color: AppColors.iris,
        child: Stack(
          children: [
            const Positioned(top: -46, right: -34, child: _Dot(size: 140, color: AppColors.sun)),
            const Positioned(top: 74, right: 30, child: _Dot(size: 14, color: AppColors.mint)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 35),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user.displayName,
                                    style: theme.textTheme.headlineSmall?.copyWith(fontSize: 25, color: Colors.white, height: 1.1),
                                  ),
                                ),
                                if (user.isStudent) ...[
                                  const SizedBox(width: 6),
                                  const VerifiedBadge(size: 20, color: Colors.white),
                                ],
                              ],
                            ),
                            if (enrollment != null) ...[
                              Text(
                                '${enrollment.degreeLevel.label} · ${enrollment.fieldOfStudy.name}',
                                style: onCard?.copyWith(fontWeight: FontWeight.w700, fontSize: 15),
                              ),
                              Row(
                                children: [
                                  const Icon(Icons.account_balance_outlined, size: 15, color: Colors.white),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text(enrollment.university.name, style: onCard)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (enrollment != null) ...[
                    const SizedBox(height: 18),
                    _StudyProgressBar(enrollment: enrollment),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudyProgressBar extends StatelessWidget {
  const _StudyProgressBar({required this.enrollment});

  final Enrollment enrollment;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13);
    final progress = StudyProgress.of(enrollment, DateTime.now());
    final graduation = enrollment.expectedGraduationYear;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Text('Started ${enrollment.startYear}', style: style),
            const Spacer(),
            if (graduation != null) Text('Graduates $graduation', style: style),
          ],
        ),
        if (progress != null) ...[
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.fraction,
                minHeight: 8,
                color: AppColors.sun,
                backgroundColor: Colors.white.withValues(alpha: 0.3),
              ),
            ),
          ),
          Text(
            'Year ${progress.year} of ${progress.years}',
            semanticsLabel: 'Study progress: year ${progress.year} of ${progress.years}',
            style: style?.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ],
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

/// Shown until every item is done; each open item leads to the edit screen.
class _FinishProfileCard extends StatelessWidget {
  const _FinishProfileCard({required this.items});

  final List<ChecklistItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = items.where((item) => item.done).length;

    return _SectionCard(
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

class _NetworkStats extends ConsumerWidget {
  const _NetworkStats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connections = ref.watch(connectionsProvider).value?.length;
    final groups = ref.watch(conversationsProvider).value?.where((x) => x.isGroup).length;
    final requests = ref.watch(incomingRequestCountProvider);

    return Row(
      spacing: 10,
      children: [
        _StatTile(value: connections, label: 'Connections', onTap: () => context.push('/profile/connections')),
        _StatTile(value: groups, label: 'Groups', onTap: () => context.go('/chats')),
        _StatTile(
          value: requests,
          label: requests > 0 ? 'New requests' : 'Requests',
          highlight: requests > 0,
          onTap: () => context.push('/profile/connections'),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.onTap, this.highlight = false});

  final int? value;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = highlight ? scheme.onPrimaryContainer : AppColors.ink;

    return Expanded(
      child: Semantics(
        button: true,
        label: '${value ?? 'Unknown number of'} $label',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
          color: highlight ? scheme.primaryContainer : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: highlight ? scheme.primaryContainer : scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 78,
              child: Stack(
                children: [
                  if (highlight) const Positioned(top: 10, right: 12, child: _Dot(size: 8, color: AppColors.coral)),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          value?.toString() ?? '–',
                          style: theme.textTheme.titleLarge?.copyWith(fontSize: 24, color: foreground),
                        ),
                        Text(
                          label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: highlight ? foreground : scheme.onSurfaceVariant,
                            fontWeight: highlight ? FontWeight.w700 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _SectionCard(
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
class _SkillSwapCard extends StatelessWidget {
  const _SkillSwapCard({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return _SectionCard(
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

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
