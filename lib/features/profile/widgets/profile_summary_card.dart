import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../shared/models/enrollment.dart';
import '../../../shared/models/user.dart';
import '../../../shared/widgets/brand.dart';
import '../data/study_progress.dart';

/// Who I am, like a student ID: photo, name, studies and how far through them I am.
class ProfileSummaryCard extends StatelessWidget {
  const ProfileSummaryCard({super.key, required this.user});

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
            const Positioned(top: -46, right: -34, child: StatusDot(size: 140, color: AppColors.sun)),
            const Positioned(top: 74, right: 30, child: StatusDot(size: 14, color: AppColors.mint)),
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
                    StudyProgressBar(enrollment: enrollment),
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

class StudyProgressBar extends StatelessWidget {
  const StudyProgressBar({super.key, required this.enrollment});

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

class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}
