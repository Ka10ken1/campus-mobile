import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../auth/session_controller.dart';
import '../onboarding/onboarding_providers.dart';
import 'user_info.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _savingPrivacy = false;
  bool _endingEnrollment = false;

  /// Which account action is running, so only its button shows a spinner while all of them are disabled.
  _AccountAction? _leaving;

  Future<void> _updatePrivacy(UserInfo user, PrivacySettings settings) async {
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(sessionProvider.notifier);

    // Show the choice straight away and roll back if the API refuses it.
    session.setUser(user.withPrivacy(settings));
    setState(() => _savingPrivacy = true);

    try {
      final saved = await ref.read(profileRepositoryProvider).updatePrivacy(settings);

      session.setUser(user.withPrivacy(saved));
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Privacy settings saved')));
    } catch (e) {
      session.setUser(user);
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  /// Confirms, then runs [action], which ends the session. The router then leaves this screen.
  Future<void> _leave({
    required _AccountAction kind,
    required String title,
    required String message,
    required String confirmLabel,
    required Future<void> Function() action,
    String? requireText,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      requireText: requireText,
    );

    if (!confirmed || !mounted) return;

    setState(() => _leaving = kind);

    try {
      await action();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      if (mounted) setState(() => _leaving = null);
    }
  }

  Future<void> _signOut() async {
    setState(() => _leaving = _AccountAction.signOut);

    try {
      await ref.read(sessionProvider.notifier).signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
        setState(() => _leaving = null);
      }
    }
  }

  Future<void> _deactivateAccount() => _leave(
        kind: _AccountAction.deactivate,
        title: 'Deactivate your account?',
        message: 'Your profile will be hidden and you\'ll be signed out on every device. '
            'Sign in again any time to reactivate it.',
        confirmLabel: 'Deactivate',
        action: ref.read(sessionProvider.notifier).deactivateAccount,
      );

  Future<void> _deleteAccount() => _leave(
        kind: _AccountAction.delete,
        title: 'Delete your account?',
        message: 'This can\'t be undone. Your profile, studies and university emails will be removed and you\'ll be '
            'signed out on every device. Signing in again will start a brand-new account.\n\n'
            'If you only want a break, deactivate your account instead.',
        confirmLabel: 'Delete',
        requireText: 'DELETE',
        action: ref.read(sessionProvider.notifier).deleteAccount,
      );

  Future<void> _endEnrollment(String enrollmentId) async {
    if (_endingEnrollment) return;

    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmDestructive(
      context,
      title: 'End your enrollment?',
      message: 'Use this when you graduate or change studies. You\'ll be taken to set up your studies again next.',
      confirmLabel: 'End enrollment',
    );

    if (!confirmed || !mounted) return;

    setState(() => _endingEnrollment = true);

    try {
      await ref.read(onboardingRepositoryProvider).endEnrollment(enrollmentId);
      // Without an enrollment the router sends the user to onboarding.
      await ref.read(sessionProvider.notifier).reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _endingEnrollment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final privacy = user.privacy;
    final enrollment = user.currentEnrollment;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (user.email != null) ...[
                      Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                          leading: IconBadge(
                            icon: Icons.alternate_email,
                            background: scheme.primaryContainer,
                            foreground: scheme.onPrimaryContainer,
                            size: 32,
                          ),
                          title: const Text('Signed in as'),
                          subtitle: Text(user.email!),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Privacy', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 20),
                            _AudiencePicker(
                              icon: Icons.visibility_outlined,
                              background: scheme.primaryContainer,
                              foreground: scheme.onPrimaryContainer,
                              label: 'Who can see my profile',
                              value: privacy.profileVisibility,
                              enabled: !_savingPrivacy,
                              onChanged: (value) => _updatePrivacy(
                                user,
                                PrivacySettings(profileVisibility: value, messagePermission: privacy.messagePermission),
                              ),
                            ),
                            const SizedBox(height: 24),
                            _AudiencePicker(
                              icon: Icons.chat_bubble_outline,
                              background: AppColors.mintContainer,
                              foreground: AppColors.onMintContainer,
                              label: 'Who can message me',
                              helper: 'Students you\'re connected with can always message you.',
                              value: privacy.messagePermission,
                              enabled: !_savingPrivacy,
                              onChanged: (value) => _updatePrivacy(
                                user,
                                PrivacySettings(profileVisibility: privacy.profileVisibility, messagePermission: value),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                        leading: IconBadge(
                          icon: Icons.block,
                          background: scheme.tertiaryContainer,
                          foreground: scheme.onTertiaryContainer,
                          size: 32,
                        ),
                        title: const Text('Blocked users'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/profile/settings/blocked'),
                      ),
                    ),
                    if (enrollment != null) ...[
                      const SizedBox(height: 16),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                          leading: IconBadge(
                            icon: Icons.school_outlined,
                            background: AppColors.mintContainer,
                            foreground: AppColors.onMintContainer,
                            size: 32,
                          ),
                          title: const Text('End enrollment'),
                          subtitle: Text('Graduated or switching studies at ${enrollment.university.name}?'),
                          trailing: _endingEnrollment
                              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                              : const Icon(Icons.chevron_right),
                          onTap: _endingEnrollment ? null : () => _endEnrollment(enrollment.id),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: _leaving != null ? null : _signOut,
                      icon: _leaving == _AccountAction.signOut
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: scheme.primary),
                            )
                          : const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                    const SizedBox(height: 32),
                    const SectionLabel('Danger zone'),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _leaving != null ? null : _deactivateAccount,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.dangerBorder, width: 2),
                      ),
                      child: _leaving == _AccountAction.deactivate
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.danger),
                            )
                          : const Text('Deactivate account'),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _leaving != null ? null : _deleteAccount,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                      child: _leaving == _AccountAction.delete ? const ButtonSpinner() : const Text('Delete account'),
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

enum _AccountAction { signOut, deactivate, delete }

class _AudiencePicker extends StatelessWidget {
  const _AudiencePicker({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.helper,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String label;
  final Audience value;
  final bool enabled;
  final ValueChanged<Audience> onChanged;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconBadge(icon: icon, background: background, foreground: foreground, size: 32),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyLarge)),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<Audience>(
          showSelectedIcon: false,
          segments: [
            for (final audience in Audience.values) ButtonSegment(value: audience, label: Text(audience.label)),
          ],
          selected: {value},
          onSelectionChanged: enabled ? (selection) => onChanged(selection.single) : null,
        ),
        if (helper != null) ...[
          const SizedBox(height: 8),
          Text(
            helper!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
