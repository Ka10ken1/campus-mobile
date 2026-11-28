import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/models/user.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../auth/session_controller.dart';
import '../../chat/chat_providers.dart';
import '../../onboarding/onboarding_providers.dart';
import '../../policies/data/models.dart';
import '../../policies/widgets/open_policy.dart';
import '../../service_tier/service_tier_providers.dart';
import '../widgets/audience_sheet.dart';
import '../widgets/settings_cards.dart';
import '../widgets/settings_rows.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _savingPrivacy = false;
  bool _endingEnrollment = false;
  bool _signingOut = false;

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
      messenger.showError(e);
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  Future<void> _chooseVisibility(UserInfo user) async {
    final university = user.currentEnrollment?.university.name;
    final choice = await showAudienceSheet(
      context,
      title: 'Who can see my profile',
      description: 'This decides who finds you in Discover and who can open your profile.',
      current: user.privacy.profileVisibility,
      explanations: {
        Audience.everyone: 'Any student on Campus can find you and view your profile.',
        Audience.sameUniversity: university == null ? 'Only students at your university.' : 'Only students at $university.',
        Audience.nobody: 'Hidden from Discover, and nobody can open your profile. Your chats keep working.',
      },
    );

    if (choice == null || choice == user.privacy.profileVisibility || !mounted) return;

    await _updatePrivacy(
      user,
      PrivacySettings(profileVisibility: choice, messagePermission: user.privacy.messagePermission),
    );
  }

  Future<void> _chooseMessaging(UserInfo user) async {
    final university = user.currentEnrollment?.university.name;
    final choice = await showAudienceSheet(
      context,
      title: 'Who can message me',
      description: 'Students you\'re connected with can always message you.',
      current: user.privacy.messagePermission,
      explanations: {
        Audience.everyone: 'Any student can start a chat with you.',
        Audience.sameUniversity: university == null
            ? 'Students at your university, and your connections.'
            : 'Students at $university, and your connections.',
        Audience.nobody: 'Only students you\'re connected with.',
      },
    );

    if (choice == null || choice == user.privacy.messagePermission || !mounted) return;

    await _updatePrivacy(
      user,
      PrivacySettings(profileVisibility: user.privacy.profileVisibility, messagePermission: choice),
    );
  }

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
      messenger.showError(e);
    } finally {
      if (mounted) setState(() => _endingEnrollment = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _signingOut = true);

    try {
      await ref.read(sessionProvider.notifier).signOut();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showError(e);
        setState(() => _signingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return Scaffold(appBar: AppBar(), body: const SkeletonForm());

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final privacy = user.privacy;
    final enrollment = user.currentEnrollment;
    final blockedCount = ref.watch(blockedUsersProvider).value?.length;
    final tier = ref.watch(serviceTierProvider).value;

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
                    Text('Settings', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 18),
                    AccountCard(user: user),
                    if (tier != null) ...[
                      const SizedBox(height: 14),
                      PlanCard(tier: tier),
                    ],
                    const SizedBox(height: 22),
                    const SettingsGroupLabel('Privacy'),
                    SettingsGroup(
                      children: [
                        SettingRow(
                          icon: Icons.visibility_outlined,
                          iconBackground: scheme.primaryContainer,
                          iconForeground: scheme.onPrimaryContainer,
                          title: 'Who can see my profile',
                          value: privacy.profileVisibility.label,
                          onTap: _savingPrivacy ? null : () => _chooseVisibility(user),
                        ),
                        SettingRow(
                          icon: Icons.chat_bubble_outline,
                          iconBackground: AppColors.mintContainer,
                          iconForeground: AppColors.onMintContainer,
                          title: 'Who can message me',
                          value: privacy.messagePermission.label,
                          onTap: _savingPrivacy ? null : () => _chooseMessaging(user),
                        ),
                        SettingRow(
                          icon: Icons.block,
                          iconBackground: scheme.tertiaryContainer,
                          iconForeground: scheme.onTertiaryContainer,
                          title: 'Blocked users',
                          value: blockedCount?.toString(),
                          valueMuted: true,
                          onTap: () => context.push('/profile/settings/blocked'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        'Students you\'re connected with can always message you.',
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 13),
                      ),
                    ),
                    if (enrollment != null) ...[
                      const SizedBox(height: 22),
                      const SettingsGroupLabel('Studies'),
                      SettingsGroup(
                        children: [
                          SettingRow(
                            icon: Icons.school_outlined,
                            iconBackground: scheme.secondaryContainer,
                            iconForeground: scheme.onSecondaryContainer,
                            title: 'End enrollment',
                            subtitle: 'Graduated or switching studies at ${enrollment.university.name}?',
                            busy: _endingEnrollment,
                            onTap: _endingEnrollment ? null : () => _endEnrollment(enrollment.id),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    const SettingsGroupLabel('About'),
                    SettingsGroup(
                      children: [
                        SettingRow(
                          icon: Icons.lock_outline,
                          iconBackground: AppColors.mintContainer,
                          iconForeground: AppColors.onMintContainer,
                          title: 'Privacy Policy',
                          onTap: () => openPolicy(context, policyUrl(privacyPolicySlug)),
                        ),
                        SettingRow(
                          icon: Icons.description_outlined,
                          iconBackground: scheme.primaryContainer,
                          iconForeground: scheme.onPrimaryContainer,
                          title: 'Terms of Service',
                          onTap: () => openPolicy(context, policyUrl(termsOfServiceSlug)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const SettingsGroupLabel('Account'),
                    SettingsGroup(
                      children: [
                        SettingRow(
                          icon: Icons.logout,
                          iconBackground: const Color(0xFFF3EFF7),
                          iconForeground: AppColors.ink,
                          title: 'Sign out',
                          showChevron: false,
                          busy: _signingOut,
                          onTap: _signingOut ? null : _signOut,
                        ),
                        SettingRow(
                          icon: Icons.delete_outline,
                          iconBackground: const Color(0xFFFCE8E6),
                          iconForeground: AppColors.danger,
                          title: 'Deactivate or delete account',
                          destructive: true,
                          onTap: () => context.push('/profile/settings/account'),
                        ),
                      ],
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
