import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import 'calendar_providers.dart';
import 'models.dart';
import 'widgets.dart';

/// The upcoming study sessions of one chat, with a way to plan another.
class ConversationSessionsScreen extends ConsumerWidget {
  const ConversationSessionsScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(conversationSessionsProvider(conversationId));

    return Scaffold(
      appBar: AppBar(title: const Text('Study sessions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/chats/$conversationId/sessions/new'),
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Plan a session', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: AsyncSwitcher(
        value: async,
        loading: () => const SkeletonCards(count: 3, height: 96),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(error).message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => ref.invalidate(conversationSessionsProvider(conversationId)),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (sessions) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(conversationSessionsProvider(conversationId));
            await ref.read(conversationSessionsProvider(conversationId).future).catchError((_) => <StudySession>[]);
          },
          child: sessions.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(32, 72, 32, 120),
                  children: [
                    Center(
                      child: Transform.rotate(
                        angle: -0.1,
                        child: const IconBadge(
                          icon: Icons.event_note_rounded,
                          background: AppColors.sun,
                          foreground: AppColors.ink,
                          size: 84,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('No sessions yet', textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      'Pick a time and place. Everyone in this chat can say if they are in, and it lands in their Plan.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                )
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => SessionCard(
                    session: sessions[index],
                    onTap: () => context.push('/plan/session/${sessions[index].id}', extra: sessions[index]),
                  ),
                ),
        ),
      ),
    );
  }
}
