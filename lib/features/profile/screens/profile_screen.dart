import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../auth/session_controller.dart';
import '../../discover/data/models.dart' show ProfilePreview;
import '../data/study_progress.dart';
import '../widgets/network_stats.dart';
import '../widgets/profile_cards.dart';
import '../widgets/profile_summary_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).value;

    if (user == null) return const Scaffold(body: SkeletonCards(count: 4, height: 120));

    final checklist = profileChecklist(user);
    final incomplete = checklist.any((item) => !item.done);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Profile', style: Theme.of(context).textTheme.headlineMedium)),
                        IconButton(
                          tooltip: 'Settings',
                          onPressed: () => context.push('/profile/settings'),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.ink,
                            fixedSize: const Size(44, 44),
                            side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                          ),
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      ],
                    ),
                    ProfileSummaryCard(user: user),
                    if (incomplete) FinishProfileCard(items: checklist),
                    const NetworkStats(),
                    Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => context.push('/profile/edit'),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit profile'),
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/discover/${user.id}',
                              extra: ProfilePreview(displayName: user.displayName, avatarUrl: user.avatarUrl),
                            ),
                            icon: const Icon(Icons.visibility_outlined, size: 18),
                            label: const Text('View as others'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50),
                              foregroundColor: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (user.bio != null || user.interests.isNotEmpty) AboutCard(user: user),
                    if (user.canTeach.isNotEmpty || user.wantsToLearn.isNotEmpty) SkillSwapCard(user: user),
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
