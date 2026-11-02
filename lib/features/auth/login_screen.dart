import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/async_action.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import 'google_sign_in_service.dart';
import 'session_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with AsyncActionState<LoginScreen> {
  final _devEmail = TextEditingController();

  @override
  void dispose() {
    _devEmail.dispose();
    super.dispose();
  }

  Future<void> _googleSignIn() async {
    try {
      await ref.read(sessionProvider.notifier).signInWithGoogle();
    } on SignInCancelled {
      // The user backed out of the account picker; nothing to report.
    }
  }

  Future<void> _devSignIn() async {
    // The "dev:" prefix is added below, so drop one if it was typed by hand.
    final email = _devEmail.text.trim().replaceFirst(RegExp(r'^dev:'), '');

    if (email.isEmpty) throw ApiException(message: 'Enter an email.');

    await ref.read(sessionProvider.notifier).signInWithGoogleIdToken('dev:$email');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                children: [
                  HeroHeader(
                    padding: EdgeInsets.fromLTRB(24, MediaQuery.paddingOf(context).top + 40, 24, 48),
                    child: Column(
                      children: [
                        const AppLogo(size: 84),
                        const SizedBox(height: 24),
                        Text('Campus', style: theme.textTheme.displayMedium?.copyWith(color: scheme.onPrimary)),
                        const SizedBox(height: 6),
                        Text(
                          'Your university, your people.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onPrimary.withValues(alpha: 0.85)),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SafeArea(
                      top: false,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Find your', style: theme.textTheme.headlineMedium),
                                    Highlight('study crew', style: theme.textTheme.headlineMedium),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Meet students who study what you study.',
                                  style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                                const SizedBox(height: 24),
                                const _Feature(
                                  icon: Icons.search,
                                  background: Color(0xFFE7E4FF),
                                  foreground: AppColors.irisDeep,
                                  text: 'Meet students on your path, at any university',
                                ),
                                const SizedBox(height: 14),
                                const _Feature(
                                  icon: Icons.groups_2_outlined,
                                  background: AppColors.mintContainer,
                                  foreground: AppColors.onMintContainer,
                                  text: 'Chat one to one or start a study group',
                                ),
                                const SizedBox(height: 14),
                                const _Feature(
                                  icon: Icons.verified_outlined,
                                  background: Color(0xFFFFE1E4),
                                  foreground: Color(0xFF5A0E18),
                                  text: 'Every profile belongs to a verified student',
                                ),
                                const SizedBox(height: 28),
                                FilledButton.icon(
                                  onPressed: busy ? null : () => runAction(_googleSignIn),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.ink,
                                    minimumSize: const Size(64, 56),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                  ),
                                  icon: busy ? const ButtonSpinner() : const _GoogleBadge(),
                                  label: const Text('Continue with Google'),
                                ),
                                if (error != null) ...[
                                  const SizedBox(height: 16),
                                  ErrorBanner(message: error!),
                                ],
                                if (kDebugMode) ..._buildDevSignIn(theme),
                                const Spacer(),
                                const SizedBox(height: 24),
                                Text(
                                  'You\'ll verify your university email in the next step.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDevSignIn(ThemeData theme) {
    return [
      const SizedBox(height: 28),
      Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'DEVELOPMENT',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, letterSpacing: 1.2),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _devEmail,
        enabled: !busy,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => runAction(_devSignIn),
        decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.alternate_email)),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: busy ? null : () => runAction(_devSignIn),
        child: const Text('Sign in as this email'),
      ),
    ];
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.background, required this.foreground, required this.text});

  final IconData icon;
  final Color background;
  final Color foreground;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconBadge(icon: icon, background: background, foreground: foreground),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyLarge)),
      ],
    );
  }
}

class _GoogleBadge extends StatelessWidget {
  const _GoogleBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      child: const Text(
        'G',
        style: TextStyle(color: Color(0xFF4285F4), fontWeight: FontWeight.w800, fontSize: 15, height: 1),
      ),
    );
  }
}
