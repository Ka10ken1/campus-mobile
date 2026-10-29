import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import 'chat_providers.dart';
import 'models.dart';
import 'time_format.dart';

class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final conversations = ref.watch(conversationsProvider);
    final myId = ref.watch(sessionProvider).value?.id;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Highlight('Chats', style: theme.textTheme.headlineMedium),
            ),
            Expanded(
              child: conversations.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(ApiException.from(e).message, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => ref.invalidate(conversationsProvider),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (items) => RefreshIndicator(
                  onRefresh: () => ref.read(conversationsProvider.notifier).refresh(),
                  child: items.isEmpty
                      ? const _EmptyChats()
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 4),
                          itemBuilder: (context, index) => _ConversationTile(
                            conversation: items[index],
                            myId: myId,
                            onTap: () => context.push('/chats/${items[index].id}'),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.myId, required this.onTap});

  final Conversation conversation;
  final String? myId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final user = conversation.otherUser;
    final lastMessage = conversation.lastMessage;
    final unread = conversation.unreadCount > 0;
    final preview = lastMessage == null
        ? ''
        : lastMessage.senderId == myId
            ? 'You: ${lastMessage.body}'
            : lastMessage.body;

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      leading: Opacity(
        opacity: user.isDeactivated ? 0.5 : 1,
        child: UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 26),
      ),
      title: Text(
        user.displayName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          color: user.isDeactivated ? scheme.onSurfaceVariant : null,
        ),
      ),
      subtitle: Text(
        preview,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: unread ? scheme.onSurface : scheme.onSurfaceVariant,
          fontWeight: unread ? FontWeight.w700 : null,
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatChatListTime(conversation.lastActivity),
            style: theme.textTheme.labelSmall?.copyWith(color: unread ? scheme.primary : scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          if (unread)
            Badge(
              label: Text('${conversation.unreadCount}'),
              backgroundColor: scheme.primary,
            )
          else
            const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _EmptyChats extends StatelessWidget {
  const _EmptyChats();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Scrollable so pull-to-refresh still works.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
      children: [
        Icon(Icons.forum_outlined, size: 56, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text('No chats yet', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
        Text(
          'Find students in Discover and say hi.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton(onPressed: () => context.go('/discover'), child: const Text('Go to Discover')),
        ),
      ],
    );
  }
}
