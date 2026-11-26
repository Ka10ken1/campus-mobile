import 'package:flutter/material.dart';

import '../../../core/files/file_types.dart';
import '../../../core/theme.dart';
import '../../../shared/models/user.dart';
import '../../../shared/widgets/brand.dart';
import '../../service_tier/data/models.dart';

class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(user.displayName, style: theme.textTheme.titleMedium),
                if (user.email case final email?) Text(email, style: muted),
                Text('Signed in with Google', style: muted?.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The user's service tier and how much of each allowance they've used.
class PlanCard extends StatelessWidget {
  const PlanCard({super.key, required this.tier});

  final ServiceTierInfo tier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final endsAt = tier.endsAt;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: AppColors.ink,
        child: Stack(
          children: [
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(color: AppColors.iris, shape: BoxShape.circle),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'YOUR PLAN',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: const Color(0xFFD9D4E4),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(tier.name, style: theme.textTheme.titleLarge?.copyWith(fontSize: 24, color: Colors.white)),
                  if (endsAt != null)
                    Text(
                      'Until ${localizations.formatMediumDate(endsAt.toLocal())}',
                      style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFD9D4E4)),
                    ),
                  for (final allowance in tier.features.values) ...[
                    const SizedBox(height: 14),
                    _AllowanceRow(allowance: allowance),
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

class _AllowanceRow extends StatelessWidget {
  const _AllowanceRow({required this.allowance});

  final FeatureAllowance allowance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final limit = allowance.limit;
    final used = allowance.used;

    final (value, fraction) = switch (allowance) {
      FeatureAllowance(isEnabled: false) => ('Not included', null),
      FeatureAllowance(feature: Features.uploadMaxSize) when limit != null => ('Up to ${formatFileSize(limit)}', null),
      FeatureAllowance(kind: 'Toggle') => ('Included', null),
      _ when limit == null => ('Unlimited', null),
      _ when used != null => ('$used of $limit', limit == 0 ? 1.0 : (used / limit).clamp(0.0, 1.0)),
      _ => ('$limit', null),
    };

    final text = theme.textTheme.bodyMedium?.copyWith(color: Colors.white);
    final dim = !allowance.isEnabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(child: Text(allowance.name, style: text)),
            Text(
              value,
              style: text?.copyWith(
                fontWeight: FontWeight.w700,
                color: dim ? const Color(0xFFD9D4E4) : Colors.white,
              ),
            ),
          ],
        ),
        if (fraction != null)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                color: fraction >= 1 ? AppColors.coral : AppColors.sun,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
              ),
            ),
          ),
      ],
    );
  }
}
