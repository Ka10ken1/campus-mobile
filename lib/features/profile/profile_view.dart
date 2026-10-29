import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../onboarding/models.dart';

/// A student's profile laid out as a social card. Shared by my profile and other students' profiles;
/// [action] is what differs (Edit profile vs. Message).
class ProfileView extends StatelessWidget {
  const ProfileView({
    super.key,
    required this.displayName,
    required this.isStudent,
    required this.interests,
    this.avatarUrl,
    this.bio,
    this.enrollment,
    this.action,
    this.emptyAboutHint,
    this.sharedInterests = const {},
  });

  final String displayName;
  final String? avatarUrl;
  final bool isStudent;
  final String? bio;
  final List<String> interests;
  final Enrollment? enrollment;
  final Widget? action;

  /// Shown instead of the bio and interests when both are empty.
  final String? emptyAboutHint;

  /// Lowercased interests the viewer also has; they get highlighted.
  final Set<String> sharedInterests;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final enrollment = this.enrollment;
    final hasAbout = bio != null || interests.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: AppColors.sun, shape: BoxShape.circle),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, shape: BoxShape.circle),
                child: UserAvatar(name: displayName, url: avatarUrl, radius: 38),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: displayName,
                      children: [
                        if (isStudent)
                          const WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Tooltip(
                                message: 'Verified student',
                                child: Icon(Icons.verified, size: 20, color: AppColors.iris),
                              ),
                            ),
                          ),
                      ],
                    ),
                    style: theme.textTheme.titleLarge,
                  ),
                  if (enrollment != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${enrollment.degreeLevel.label} · ${enrollment.fieldOfStudy.name}',
                      style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Icon(Icons.account_balance_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Expanded(child: Text(enrollment.university.name, style: muted)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        if (bio != null) ...[
          const SizedBox(height: 20),
          Text(bio!, style: theme.textTheme.bodyLarge),
        ],
        if (interests.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final interest in interests)
                _InterestChip(label: interest, shared: sharedInterests.contains(interest.toLowerCase())),
            ],
          ),
        ],
        if (!hasAbout && emptyAboutHint != null) ...[
          const SizedBox(height: 20),
          Text(emptyAboutHint!, style: muted),
        ],
        if (action != null) ...[
          const SizedBox(height: 20),
          action!,
        ],
        if (enrollment != null) ...[
          const SizedBox(height: 24),
          _StudyStats(enrollment: enrollment),
        ],
      ],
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
