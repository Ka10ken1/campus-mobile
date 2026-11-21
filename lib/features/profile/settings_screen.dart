import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import '../files/content_types.dart';
import '../onboarding/onboarding_providers.dart';
import '../service_tier/models.dart';
import '../service_tier/service_tier_providers.dart';
import 'user_info.dart';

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
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _savingPrivacy = false);
    }
  }

  Future<void> _chooseVisibility(UserInfo user) async {
    final university = user.currentEnrollment?.university.name;
    final choice = await _showAudienceSheet(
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
    final choice = await _showAudienceSheet(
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
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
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
                    _AccountCard(user: user),
                    if (tier != null) ...[
                      const SizedBox(height: 14),
                      _PlanCard(tier: tier),
                    ],
                    const SizedBox(height: 22),
                    const _GroupLabel('Privacy'),
                    _Group(
                      children: [
                        _SettingRow(
                          icon: Icons.visibility_outlined,
                          iconBackground: scheme.primaryContainer,
                          iconForeground: scheme.onPrimaryContainer,
                          title: 'Who can see my profile',
                          value: privacy.profileVisibility.label,
                          onTap: _savingPrivacy ? null : () => _chooseVisibility(user),
                        ),
                        _SettingRow(
                          icon: Icons.chat_bubble_outline,
                          iconBackground: AppColors.mintContainer,
                          iconForeground: AppColors.onMintContainer,
                          title: 'Who can message me',
                          value: privacy.messagePermission.label,
                          onTap: _savingPrivacy ? null : () => _chooseMessaging(user),
                        ),
                        _SettingRow(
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
                      const _GroupLabel('Studies'),
                      _Group(
                        children: [
                          _SettingRow(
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
                    const _GroupLabel('Account'),
                    _Group(
                      children: [
                        _SettingRow(
                          icon: Icons.logout,
                          iconBackground: const Color(0xFFF3EFF7),
                          iconForeground: AppColors.ink,
                          title: 'Sign out',
                          showChevron: false,
                          busy: _signingOut,
                          onTap: _signingOut ? null : _signOut,
                        ),
                        _SettingRow(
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

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.user});

  final UserInfo user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(user.displayName, style: theme.textTheme.titleMedium),
                if (user.email case final email?) Text(email, style: muted),
                Text('Signed in with Google', style: muted?.copyWith(fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The user's service tier and how much of each allowance they've used.
class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.tier});

  final ServiceTierInfo tier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final localizations = MaterialLocalizations.of(context);
    final endsAt = tier.endsAt;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: ColoredBox(
        color: AppColors.ink,
        child: Stack(
          children: [
            Positioned(
              top: -40,
              right: -30,
              child: Container(
                width: 110,
                height: 110,
                decoration: const BoxDecoration(color: AppColors.iris, shape: BoxShape.circle),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'YOUR PLAN',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: const Color(0xFFD9D4E4),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Text(tier.name, style: theme.textTheme.titleLarge?.copyWith(fontSize: 24, color: Colors.white)),
                  if (endsAt != null)
                    Text(
                      'Until ${localizations.formatMediumDate(endsAt.toLocal())}',
                      style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFFD9D4E4)),
                    ),
                  for (final allowance in tier.features.values) ...[
                    const SizedBox(height: 14),
                    _AllowanceRow(allowance: allowance),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllowanceRow extends StatelessWidget {
  const _AllowanceRow({required this.allowance});

  final FeatureAllowance allowance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final limit = allowance.limit;
    final used = allowance.used;

    final (value, fraction) = switch (allowance) {
      FeatureAllowance(isEnabled: false) => ('Not included', null),
      FeatureAllowance(feature: Features.uploadMaxSize) when limit != null => ('Up to ${formatFileSize(limit)}', null),
      FeatureAllowance(kind: 'Toggle') => ('Included', null),
      _ when limit == null => ('Unlimited', null),
      _ when used != null => ('$used of $limit', limit == 0 ? 1.0 : (used / limit).clamp(0.0, 1.0)),
      _ => ('$limit', null),
    };

    final text = theme.textTheme.bodyMedium?.copyWith(color: Colors.white);
    final dim = !allowance.isEnabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          children: [
            Expanded(child: Text(allowance.name, style: text)),
            Text(
              value,
              style: text?.copyWith(
                fontWeight: FontWeight.w700,
                color: dim ? const Color(0xFFD9D4E4) : Colors.white,
              ),
            ),
          ],
        ),
        if (fraction != null)
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: fraction,
                minHeight: 6,
                color: fraction >= 1 ? AppColors.coral : AppColors.sun,
                backgroundColor: Colors.white.withValues(alpha: 0.2),
              ),
            ),
          ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: SectionLabel(text));
  }
}

/// Rows on one white card, separated by inset dividers.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final divider = Theme.of(context).colorScheme.outlineVariant;

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: divider)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 66, color: divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.iconBackground,
    required this.iconForeground,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
    this.valueMuted = false,
    this.showChevron = true,
    this.destructive = false,
    this.busy = false,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String title;
  final String? subtitle;
  final String? value;
  final bool valueMuted;
  final bool showChevron;
  final bool destructive;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = destructive ? AppColors.danger : AppColors.ink;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              IconBadge(icon: icon, background: iconBackground, foreground: iconForeground, size: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: foreground,
                        fontWeight: destructive ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    if (subtitle case final subtitle?)
                      Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 13)),
                  ],
                ),
              ),
              if (value case final value?) ...[
                const SizedBox(width: 8),
                Text(
                  value,
                  style: theme.textTheme.labelLarge?.copyWith(color: valueMuted ? scheme.onSurfaceVariant : AppColors.irisDeep),
                ),
              ],
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else if (showChevron)
                Icon(Icons.chevron_right, color: destructive ? AppColors.danger : scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picks one audience; it's saved as soon as the sheet closes on a choice.
Future<Audience?> _showAudienceSheet(
  BuildContext context, {
  required String title,
  required String description,
  required Audience current,
  required Map<Audience, String> explanations,
}) {
  return showModalBottomSheet<Audience>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: RadioGroup<Audience>(
            groupValue: current,
            onChanged: (value) => Navigator.of(context).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontSize: 24)),
                const SizedBox(height: 6),
                Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 18),
                for (final audience in Audience.values) ...[
                  _AudienceOption(
                    audience: audience,
                    explanation: explanations[audience]!,
                    selected: audience == current,
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_rounded, size: 16, color: AppColors.onMintContainer),
                    const SizedBox(width: 6),
                    Text(
                      'Saved as soon as you choose',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _AudienceOption extends StatelessWidget {
  const _AudienceOption({required this.audience, required this.explanation, required this.selected});

  final Audience audience;
  final String explanation;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: selected ? const Color(0xFFF4F2FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? AppColors.iris : scheme.outline, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(audience),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Radio<Audience>(value: audience),
              const SizedBox(width: 4),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(audience.label, style: theme.textTheme.titleMedium),
                      Text(
                        explanation,
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
