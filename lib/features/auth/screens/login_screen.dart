import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/utils/async_action.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../policies/data/models.dart';
import '../../policies/widgets/open_policy.dart';
import '../data/google_sign_in_service.dart';
import '../session_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with AsyncActionState<LoginScreen> {
  Future<void> _googleSignIn() async {
    try {
      await ref.read(sessionProvider.notifier).signInWithGoogle();
    } on SignInCancelled {
      // The user backed out of the account picker; nothing to report.
    }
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
                    padding: EdgeInsets.fromLTRB(
                      24,
                      MediaQuery.paddingOf(context).top + 40,
                      24,
                      48,
                    ),
                    child: Column(
                      children: [
                        const AppLogo(size: 84),
                        const SizedBox(height: 24),
                        Text(
                          'Campus',
                          style: theme.textTheme.displayMedium?.copyWith(
                            color: scheme.onPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your university, your people.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onPrimary.withValues(alpha: 0.85),
                          ),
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
                                    Text(
                                      'Find your',
                                      style: theme.textTheme.headlineMedium,
                                    ),
                                    Highlight(
                                      'study crew',
                                      style: theme.textTheme.headlineMedium,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Meet students who study what you study.',
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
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
                                  text:
                                      'Chat one to one or start a study group',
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
                                  onPressed: busy
                                      ? null
                                      : () => runAction(_googleSignIn),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.ink,
                                    minimumSize: const Size(64, 56),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  icon: busy
                                      ? const ButtonSpinner()
                                      : const _GoogleBadge(),
                                  label: const Text('Continue with Google'),
                                ),
                                if (error != null) ...[
                                  const SizedBox(height: 16),
                                  ErrorBanner(message: error!),
                                ],
                                const Spacer(),
                                const SizedBox(height: 24),
                                Text(
                                  'You\'ll verify your university email in the next step.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const _PolicyLinks(),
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
}

class _PolicyLinks extends StatelessWidget {
  const _PolicyLinks();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final link = TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      textStyle: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
    );

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('By continuing you agree to our', style: muted),
        TextButton(
          style: link,
          onPressed: () => openPolicy(context, policyUrl(termsOfServiceSlug)),
          child: const Text('Terms of Service'),
        ),
        Text('and', style: muted),
        TextButton(
          style: link,
          onPressed: () => openPolicy(context, policyUrl(privacyPolicySlug)),
          child: const Text('Privacy Policy'),
        ),
      ],
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.text,
  });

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
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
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
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: const Text(
        'G',
        style: TextStyle(
          color: Color(0xFF4285F4),
          fontWeight: FontWeight.w800,
          fontSize: 15,
          height: 1,
        ),
      ),
    );
  }
}
