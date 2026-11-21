import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import 'email_forms.dart';
import 'enrollment_form.dart';
import 'onboarding_providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // Lets someone who has already verified an email add another one, e.g. after a typo or a transfer.
  var _addingEmail = false;

  @override
  Widget build(BuildContext context) {
    final emails = ref.watch(universityEmailsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your profile'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
      body: SafeArea(
        child: emails.when(
          loading: () => const SkeletonForm(fields: 3),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ApiException.from(e).message, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(universityEmailsProvider),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
          data: (items) {
            final verified = items.where((email) => email.isVerified).toList();
            final pending = items.where((email) => !email.isVerified).toList();

            final showVerification = verified.isEmpty || _addingEmail;

            return ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: !showVerification
                          ? [
                              const _StepProgress(step: 2),
                              const SizedBox(height: 24),
                              const _StepHeader(
                                icon: Icons.menu_book_rounded,
                                title: 'Tell us what you study',
                                subtitle: 'This is how we match you with students on the same path.',
                              ),
                              const SizedBox(height: 28),
                              EnrollmentForm(verifiedEmails: verified),
                              const SizedBox(height: 12),
                              TextButton.icon(
                                onPressed: () => setState(() => _addingEmail = true),
                                icon: const Icon(Icons.add),
                                label: const Text('Use another university email'),
                              ),
                            ]
                          : [
                              if (verified.isNotEmpty)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => setState(() => _addingEmail = false),
                                    icon: const Icon(Icons.arrow_back),
                                    label: const Text('Back to my studies'),
                                  ),
                                ),
                              const _StepProgress(step: 1),
                              const SizedBox(height: 24),
                              const _StepHeader(
                                icon: Icons.verified_user_rounded,
                                title: 'Verify your university',
                                subtitle: 'Use your university email so we know you\'re a student.',
                              ),
                              const SizedBox(height: 28),
                              if (pending.isNotEmpty) ...[
                                for (final email in pending) ...[
                                  _PendingEmailCard(email: email.email, universityName: email.universityName),
                                  const SizedBox(height: 12),
                                  VerifyCodeForm(key: ValueKey(email.id), email: email),
                                  const SizedBox(height: 12),
                                ],
                                const SizedBox(height: 32),
                                Text('Use a different email', style: Theme.of(context).textTheme.titleMedium),
                                const SizedBox(height: 12),
                              ],
                              const AddEmailForm(),
                            ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step});

  static const _total = 2;

  final int step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      label: 'Step $step of $_total',
      excludeSemantics: true,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'STEP $step OF $_total',
          style: theme.textTheme.labelSmall?.copyWith(color: scheme.primary, letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 1; i <= _total; i++) ...[
              if (i > 1) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= step ? scheme.primary : scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(icon: icon, background: scheme.secondary, foreground: scheme.onSecondary, size: 56),
        const SizedBox(height: 16),
        Text(title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(subtitle, style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

class _PendingEmailCard extends StatelessWidget {
  const _PendingEmailCard({required this.email, required this.universityName});

  final String email;
  final String universityName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: IconBadge(
          icon: Icons.mark_email_unread_outlined,
          background: scheme.tertiaryContainer,
          foreground: scheme.onTertiaryContainer,
        ),
        title: Text(email),
        subtitle: Text('$universityName · waiting for verification'),
      ),
    );
  }
}
