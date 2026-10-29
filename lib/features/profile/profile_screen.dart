import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../onboarding/onboarding_providers.dart';
import 'studies_card.dart';
import 'user_info.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _endEnrollment(BuildContext context, WidgetRef ref, String enrollmentId) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End enrollment?'),
        content: const Text('You\'ll need to set up your studies again to keep using Campus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('End enrollment')),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(onboardingRepositoryProvider).endEnrollment(enrollmentId);
      await ref.read(sessionProvider.notifier).reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const SizedBox.shrink();

    final enrollment = user.currentEnrollment;
    final scheme = Theme.of(context).colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            _ProfileHeader(user: user),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AboutCard(user: user),
                      const SizedBox(height: 16),
                      if (enrollment != null) ...[
                        StudiesCard(enrollment: enrollment),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () => _endEnrollment(context, ref, enrollment.id),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: scheme.error,
                            side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
                          ),
                          child: const Text('End enrollment'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = theme.colorScheme.onPrimary;
    final name = user.displayName.trim();

    return HeroHeader(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 4, 16, 36),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 8),
              Text('Profile', style: theme.textTheme.titleLarge?.copyWith(color: onPrimary)),
              const Spacer(),
              IconButton(
                tooltip: 'Edit profile',
                color: onPrimary,
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push('/profile/edit'),
              ),
              IconButton(
                tooltip: 'Settings',
                color: onPrimary,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => context.push('/profile/settings'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: onPrimary, shape: BoxShape.circle),
            child: UserAvatar(name: name, url: user.avatarUrl, radius: 46),
          ),
          const SizedBox(height: 16),
          Text(
            name,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(color: onPrimary),
          ),
          if (user.email != null) ...[
            const SizedBox(height: 4),
            Text(
              user.email!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: onPrimary.withValues(alpha: 0.85)),
            ),
          ],
          if (user.isStudent) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: AppColors.sun, borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified, size: 16, color: AppColors.ink),
                  const SizedBox(width: 6),
                  Text('Verified student', style: theme.textTheme.labelLarge?.copyWith(color: AppColors.ink)),
                ],
              ),
            ),
          ],
        ],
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
    final bio = user.bio;
    final isEmpty = bio == null && user.interests.isEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('About', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (isEmpty)
              Text(
                'Add a bio and interests so other students know what you\'re into.',
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            if (bio != null) Text(bio, style: theme.textTheme.bodyLarge),
            if (bio != null && user.interests.isNotEmpty) const SizedBox(height: 16),
            if (user.interests.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final interest in user.interests)
                    Chip(
                      label: Text(interest),
                      backgroundColor: theme.colorScheme.secondaryContainer,
                      labelStyle: TextStyle(color: theme.colorScheme.onSecondaryContainer),
                      side: BorderSide.none,
                    ),
                ],
              ),
            if (isEmpty) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => context.push('/profile/edit'),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
