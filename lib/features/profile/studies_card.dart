import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../onboarding/models.dart';

class StudiesCard extends StatelessWidget {
  const StudiesCard({super.key, required this.enrollment});

  final Enrollment enrollment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final years = enrollment.expectedGraduationYear == null
        ? 'Since ${enrollment.startYear}'
        : '${enrollment.startYear} – ${enrollment.expectedGraduationYear}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Studies', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 20),
            _InfoRow(
              icon: Icons.account_balance_outlined,
              background: scheme.primaryContainer,
              foreground: scheme.onPrimaryContainer,
              label: 'University',
              value: enrollment.university.name,
            ),
            const SizedBox(height: 16),
            _InfoRow(
              icon: Icons.menu_book_outlined,
              background: scheme.secondaryContainer,
              foreground: scheme.onSecondaryContainer,
              label: 'Field of study',
              value: enrollment.fieldOfStudy.name,
            ),
            const SizedBox(height: 16),
            _InfoRow(
              icon: Icons.workspace_premium_outlined,
              background: scheme.tertiaryContainer,
              foreground: scheme.onTertiaryContainer,
              label: 'Degree',
              value: enrollment.degreeLevel.label,
            ),
            const SizedBox(height: 16),
            _InfoRow(
              icon: Icons.calendar_today_outlined,
              background: AppColors.mintContainer,
              foreground: AppColors.onMintContainer,
              label: 'Years',
              value: years,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        IconBadge(icon: icon, background: background, foreground: foreground),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              Text(value, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
      ],
    );
  }
}
