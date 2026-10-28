import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../auth/session_controller.dart';
import 'email_forms.dart';
import 'enrollment_form.dart';
import 'onboarding_providers.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emails = ref.watch(universityEmailsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your profile'),
        actions: [
          TextButton(
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: SafeArea(
        child: emails.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(e).message),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(universityEmailsProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
          data: (items) {
            final verified = items.where((email) => email.isVerified).toList();
            final pending = items.where((email) => !email.isVerified).toList();

            return Center(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.all(24),
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: verified.isNotEmpty
                          ? [
                              Text('Tell us what you study', style: theme.textTheme.headlineSmall),
                              const SizedBox(height: 16),
                              EnrollmentForm(verifiedEmails: verified),
                            ]
                          : [
                              Text('Verify your university', style: theme.textTheme.headlineSmall),
                              const SizedBox(height: 8),
                              const Text('Use your university email so we know you\'re a student.'),
                              const SizedBox(height: 24),
                              if (pending.isNotEmpty) ...[
                                for (final email in pending)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.mark_email_unread_outlined),
                                    title: Text(email.email),
                                    subtitle: Text('${email.universityName} · waiting for verification'),
                                  ),
                                const SizedBox(height: 8),
                                const VerifyTokenForm(),
                                const SizedBox(height: 32),
                                Text('Use a different email', style: theme.textTheme.titleSmall),
                                const SizedBox(height: 12),
                              ],
                              const AddEmailForm(),
                            ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
