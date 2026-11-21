import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../auth/session_controller.dart';

enum _Leaving { deactivate, delete }

/// Taking a break and leaving for good, side by side so the difference is clear before choosing.
class LeaveAccountScreen extends ConsumerStatefulWidget {
  const LeaveAccountScreen({super.key});

  @override
  ConsumerState<LeaveAccountScreen> createState() => _LeaveAccountScreenState();
}

class _LeaveAccountScreenState extends ConsumerState<LeaveAccountScreen> {
  /// Which action is running, so only its button shows a spinner while both are disabled.
  _Leaving? _leaving;

  /// Confirms, then runs [action], which ends the session. The router then leaves this screen.
  Future<void> _leave({
    required _Leaving kind,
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

  Future<void> _deactivate() => _leave(
        kind: _Leaving.deactivate,
        title: 'Deactivate your account?',
        message: 'Your profile will be hidden and you\'ll be signed out on every device. '
            'Sign in again any time to reactivate it.',
        confirmLabel: 'Deactivate',
        action: ref.read(sessionProvider.notifier).deactivateAccount,
      );

  Future<void> _delete() => _leave(
        kind: _Leaving.delete,
        title: 'Delete your account?',
        message: 'This can\'t be undone. Your profile, studies and university emails will be removed and you\'ll be '
            'signed out on every device. Signing in again will start a brand-new account.\n\n'
            'If you only want a break, deactivate your account instead.',
        confirmLabel: 'Delete',
        requireText: 'DELETE',
        action: ref.read(sessionProvider.notifier).deleteAccount,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _leaving != null;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Deactivate or delete your account', style: theme.textTheme.headlineMedium?.copyWith(height: 1.1)),
                    const SizedBox(height: 10),
                    Text(
                      'Need a break, or leaving for good? Either way you\'ll be signed out on every device.',
                      style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 22),
                    _OptionCard(
                      icon: Icons.pause_circle_outline,
                      iconBackground: theme.colorScheme.secondaryContainer,
                      iconForeground: theme.colorScheme.onSecondaryContainer,
                      title: 'Take a break',
                      subtitle: 'Deactivate',
                      points: const [
                        'Your profile is hidden from other students.',
                        'Everything is kept as it is.',
                        'Sign in again any time to reactivate it.',
                      ],
                      button: OutlinedButton(
                        onPressed: busy ? null : _deactivate,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.dangerBorder, width: 2),
                        ),
                        child: _leaving == _Leaving.deactivate
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.danger),
                              )
                            : const Text('Deactivate account'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _OptionCard(
                      icon: Icons.delete_outline,
                      iconBackground: const Color(0xFFFCE8E6),
                      iconForeground: AppColors.danger,
                      title: 'Leave for good',
                      subtitle: 'Delete',
                      points: const [
                        'Your profile, studies and university emails are removed.',
                        'This can\'t be undone.',
                        'Signing in again starts a brand-new account.',
                      ],
                      button: FilledButton(
                        onPressed: busy ? null : _delete,
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 50), backgroundColor: AppColors.danger),
                        child: _leaving == _Leaving.delete ? const ButtonSpinner() : const Text('Delete account'),
                      ),
                      footnote: 'You\'ll type DELETE to confirm.',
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

class _OptionCard extends StatelessWidget {
  const _OptionCard({
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    required this.subtitle,
    required this.points,
    required this.button,
    this.footnote,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final String subtitle;
  final List<String> points;
  final Widget button;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, background: iconBackground, foreground: iconForeground),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleLarge?.copyWith(fontSize: 20)),
                  Text(subtitle, style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (final point in points)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(padding: EdgeInsets.only(top: 9, right: 10), child: _Bullet()),
                  Expanded(child: Text(point, style: theme.textTheme.bodyLarge?.copyWith(height: 1.45))),
                ],
              ),
            ),
          const SizedBox(height: 10),
          button,
          if (footnote case final footnote?) ...[
            const SizedBox(height: 10),
            Text(footnote, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          ],
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: const BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
    );
  }
}
