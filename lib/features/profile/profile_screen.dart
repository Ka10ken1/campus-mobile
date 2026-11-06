import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import '../connections/connections_providers.dart';
import 'profile_view.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enrollment = user.currentEnrollment;
    final connections = ref.watch(connectionsProvider).value?.length;
    final groups = ref.watch(conversationsProvider).value?.where((x) => x.isGroup).length;
    final requests = ref.watch(incomingRequestCountProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  HeroHeader(
                    padding: EdgeInsets.fromLTRB(20, topInset + 20, 20, 64),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 46),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                user.displayName,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.headlineSmall?.copyWith(fontSize: 28, color: Colors.white),
                              ),
                            ),
                            if (user.isStudent) ...[
                              const SizedBox(width: 7),
                              const VerifiedBadge(size: 22, color: Colors.white),
                            ],
                          ],
                        ),
                        if (enrollment != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${enrollment.degreeLevel.label} · ${enrollment.fieldOfStudy.name}',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            enrollment.university.name,
                            style: theme.textTheme.bodyMedium?.copyWith(color: Colors.white),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 46),
                ],
              ),
              Positioned(
                top: topInset + 8,
                right: 14,
                child: IconButton(
                  tooltip: 'Settings',
                  onPressed: () => context.push('/profile/settings'),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.ink,
                    fixedSize: const Size(44, 44),
                  ),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 0,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Row(
                      spacing: 10,
                      children: [
                        _StatCard(
                          value: connections,
                          label: 'Connections',
                          onTap: () => context.push('/profile/connections'),
                        ),
                        _StatCard(value: groups, label: 'Groups', onTap: () => context.go('/chats')),
                        _StatCard(
                          value: requests,
                          label: 'Requests',
                          highlight: requests > 0,
                          onTap: () => context.push('/profile/connections'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: SectionLabel('About me')),
                        FilledButton.tonalIcon(
                          onPressed: () => context.push('/profile/edit'),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text('Edit profile'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
                            shape: const StadiumBorder(),
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: AppColors.irisDeep,
                            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ProfileView(
                      displayName: user.displayName,
                      avatarUrl: user.avatarUrl,
                      isStudent: user.isStudent,
                      bio: user.bio,
                      interests: user.interests,
                      canTeach: user.canTeach,
                      wantsToLearn: user.wantsToLearn,
                      enrollment: enrollment,
                      showHeader: false,
                      showAboutLabel: false,
                      emptyAboutHint: 'Add a bio, interests and skills you can teach or want to learn so other students can find you.',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label, required this.onTap, this.highlight = false});

  final int? value;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Expanded(
      child: Semantics(
        button: true,
        label: '${value ?? 'Unknown number of'} $label',
        excludeSemantics: true,
        onTap: onTap,
        child: Material(
        color: Colors.white,
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 84,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value?.toString() ?? '–',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 24,
                    color: highlight ? AppColors.irisDeep : null,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
