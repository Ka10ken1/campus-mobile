import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import 'user_info.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _savingPrivacy = false;
  bool _deleting = false;

  Future<void> _updatePrivacy(UserInfo user, PrivacySettings settings) async {
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _savingPrivacy = true);

    try {
      final saved = await ref.read(profileRepositoryProvider).updatePrivacy(settings);

      ref.read(sessionProvider.notifier).setUser(user.withPrivacy(saved));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'Your profile will disappear from Campus and you\'ll be signed out on every device. '
          'You won\'t be able to sign in with this account again.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _deleting = true);

    try {
      // Signing out clears the session, and the router then leaves this screen.
      await ref.read(sessionProvider.notifier).deleteAccount();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final privacy = user.privacy;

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
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: _deleting ? null : () => ref.read(sessionProvider.notifier).signOut(),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _deleting ? null : _deleteAccount,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.error,
                        side: BorderSide(color: scheme.error.withValues(alpha: 0.4)),
                      ),
                      child: _deleting ? const ButtonSpinner() : const Text('Delete account'),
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

class _AudiencePicker extends StatelessWidget {
  const _AudiencePicker({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final IconData icon;
  final Color background;
  final Color foreground;
  final String label;
  final Audience value;
  final bool enabled;
  final ValueChanged<Audience> onChanged;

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
      ],
    );
  }
}
