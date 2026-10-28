import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../auth/session_controller.dart';
import '../onboarding/onboarding_providers.dart';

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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          TextButton(
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 40,
                backgroundImage: user.avatarUrl == null ? null : NetworkImage(user.avatarUrl!),
                child: user.avatarUrl == null
                    ? Text(user.displayName.characters.first.toUpperCase(), style: theme.textTheme.headlineMedium)
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            Text(user.displayName, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
            if (user.email != null) Text(user.email!, style: theme.textTheme.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: 32),
            if (enrollment != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(enrollment.university.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text('${enrollment.degreeLevel.label} · ${enrollment.fieldOfStudy.name}'),
                      const SizedBox(height: 4),
                      Text(
                        enrollment.expectedGraduationYear == null
                            ? 'Since ${enrollment.startYear}'
                            : '${enrollment.startYear} – ${enrollment.expectedGraduationYear}',
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _endEnrollment(context, ref, enrollment.id),
                          child: const Text('End enrollment'),
                        ),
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
