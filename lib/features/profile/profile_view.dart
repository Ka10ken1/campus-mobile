import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../onboarding/models.dart';

/// A student's profile laid out as a social card. Shared by my profile and other students' profiles;
/// [action] is what differs (Edit profile vs. Connect and Message).
class ProfileView extends StatelessWidget {
  const ProfileView({
    super.key,
    required this.displayName,
    required this.isStudent,
    required this.interests,
    this.canTeach = const [],
    this.wantsToLearn = const [],
    this.avatarUrl,
    this.bio,
    this.enrollment,
    this.action,
    this.emptyAboutHint,
    this.sharedInterests = const {},
    this.myCanTeach = const {},
    this.myWantsToLearn = const {},
    this.sameUniversity = false,
    this.sameField = false,
    this.showHeader = true,
    this.showAboutLabel = true,
  });

  final String displayName;
  final String? avatarUrl;
  final bool isStudent;
  final String? bio;
  final List<String> interests;
  final List<String> canTeach;
  final List<String> wantsToLearn;
  final Enrollment? enrollment;
  final Widget? action;

  /// Shown instead of the bio and interests when both are empty.
  final String? emptyAboutHint;

  /// Lowercased interests the viewer also has; they get highlighted.
  final Set<String> sharedInterests;

  /// Lowercased skills the viewer can teach and wants to learn; matching ones get highlighted.
  final Set<String> myCanTeach;
  final Set<String> myWantsToLearn;

  /// The viewer studies at the same university or in the same field; part of the "in common" card.
  final bool sameUniversity;
  final bool sameField;

  /// Off when the screen draws its own header, like the hero on my own profile.
  final bool showHeader;

  /// Off when the screen draws its own heading above the about section.
  final bool showAboutLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final enrollment = this.enrollment;
    final hasAbout = bio != null || interests.isNotEmpty;
    final shared = [
      for (final interest in interests)
        if (sharedInterests.contains(interest.toLowerCase())) interest,
    ];
    final teachesYou = [
      for (final skill in canTeach)
        if (myWantsToLearn.contains(skill.toLowerCase())) skill,
    ];
    final wantsFromYou = [
      for (final skill in wantsToLearn)
        if (myCanTeach.contains(skill.toLowerCase())) skill,
    ];
    final hasSkills = canTeach.isNotEmpty || wantsToLearn.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, shape: BoxShape.circle),
                child: UserAvatar(name: displayName, url: avatarUrl, radius: 44),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Flexible(
                    child: Text(displayName, style: theme.textTheme.headlineSmall?.copyWith(fontSize: 28)),
                  ),
                  if (isStudent) ...[
                    const SizedBox(width: 7),
                    const VerifiedBadge(size: 22),
                  ],
                ],
              ),
              if (enrollment != null) ...[
                const SizedBox(height: 6),
                Text(
                  '${enrollment.degreeLevel.label} · ${enrollment.fieldOfStudy.name}',
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.account_balance_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(child: Text(enrollment.university.name, style: muted)),
                  ],
                ),
              ],
            ],
          ),
        if (action != null) ...[
          const SizedBox(height: 18),
          action!,
        ],
        if (sameUniversity || sameField || shared.isNotEmpty || teachesYou.isNotEmpty || wantsFromYou.isNotEmpty) ...[
          const SizedBox(height: 18),
          _InCommonCard(
            sameUniversity: sameUniversity,
            sameField: sameField,
            sharedInterests: shared,
            teachesYou: teachesYou,
            wantsFromYou: wantsFromYou,
          ),
        ],
        if (hasAbout) ...[
          SizedBox(height: showHeader ? 22 : 0),
          if (showAboutLabel) ...[
            SectionLabel(showHeader ? 'About' : 'About me'),
            const SizedBox(height: 8),
          ],
          if (bio != null) ...[
            Text(bio!, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
          ],
          if (interests.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final interest in interests)
                  _InterestChip(label: interest, shared: sharedInterests.contains(interest.toLowerCase())),
              ],
            ),
          ],
        ] else if (emptyAboutHint != null && !hasSkills) ...[
          const SizedBox(height: 20),
          Text(emptyAboutHint!, style: muted),
        ],
        if (canTeach.isNotEmpty) ...[
          const SizedBox(height: 22),
          const SectionLabel('Can teach'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final skill in canTeach)
                _InterestChip(label: skill, shared: myWantsToLearn.contains(skill.toLowerCase())),
            ],
          ),
        ],
        if (wantsToLearn.isNotEmpty) ...[
          const SizedBox(height: 22),
          const SectionLabel('Wants to learn'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final skill in wantsToLearn)
                _InterestChip(label: skill, shared: myCanTeach.contains(skill.toLowerCase())),
            ],
          ),
        ],
        if (enrollment != null) ...[
          const SizedBox(height: 24),
          _StudyStats(enrollment: enrollment),
        ],
      ],
    );
  }
}

class _InCommonCard extends StatelessWidget {
  const _InCommonCard({
    required this.sameUniversity,
    required this.sameField,
    required this.sharedInterests,
    required this.teachesYou,
    required this.wantsFromYou,
  });

  final bool sameUniversity;
  final bool sameField;
  final List<String> sharedInterests;
  final List<String> teachesYou;
  final List<String> wantsFromYou;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = (sameUniversity ? 1 : 0) + (sameField ? 1 : 0) + sharedInterests.length + teachesYou.length + wantsFromYou.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            count == 1 ? 'You have 1 thing in common' : 'You have $count things in common',
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSecondaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (sameUniversity)
                const InfoChip(label: 'Same university', background: Colors.white, foreground: AppColors.ink),
              if (sameField) const InfoChip(label: 'Same field', background: Colors.white, foreground: AppColors.ink),
              for (final interest in sharedInterests)
                InfoChip(label: '♥ $interest', background: AppColors.sun, foreground: AppColors.ink),
              for (final skill in teachesYou)
                InfoChip(label: 'Teaches $skill', background: Colors.white, foreground: AppColors.ink),
              for (final skill in wantsFromYou)
                InfoChip(label: 'Wants to learn $skill', background: Colors.white, foreground: AppColors.ink),
            ],
          ),
        ],
      ),
    );
  }
}

class _InterestChip extends StatelessWidget {
  const _InterestChip({required this.label, required this.shared});

  final String label;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: shared ? AppColors.sun : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shared) ...[
            const Icon(Icons.favorite, size: 14, color: AppColors.ink),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(color: shared ? AppColors.ink : scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class _StudyStats extends StatelessWidget {
  const _StudyStats({required this.enrollment});

  final Enrollment enrollment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final graduation = enrollment.expectedGraduationYear;

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            value: enrollment.degreeLevel.label,
            label: 'Degree',
            background: scheme.primaryContainer,
            foreground: scheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            value: '${enrollment.startYear}',
            label: 'Started',
            background: scheme.secondaryContainer,
            foreground: scheme.onSecondaryContainer,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            value: graduation == null ? '—' : '$graduation',
            label: 'Graduates',
            background: AppColors.mintContainer,
            foreground: AppColors.onMintContainer,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.background, required this.foreground});

  final String value;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(color: foreground),
          ),
          const SizedBox(height: 2),
          Text(label, style: theme.textTheme.labelMedium?.copyWith(color: foreground.withValues(alpha: 0.8))),
        ],
      ),
    );
  }
}
