import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import 'chat_providers.dart';
import 'models.dart';
import 'time_format.dart';

// Below this many chats a search field is more clutter than help.
const _searchThreshold = 6;

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final conversations = ref.watch(conversationsProvider);
    final myId = ref.watch(sessionProvider).value?.id;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          IconButton(
            tooltip: 'New group',
            icon: const Icon(Icons.group_add_outlined),
            onPressed: () => context.push('/chats/new-group'),
          ),
        ],
      ),
      body: conversations.when(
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
        data: (items) {
          final query = _query.trim().toLowerCase();
          final visible = query.isEmpty
              ? items
              : items.where((x) => x.title.toLowerCase().contains(query)).toList();

          return RefreshIndicator(
            onRefresh: () => ref.read(conversationsProvider.notifier).refresh(),
            child: items.isEmpty
                ? const _EmptyChats()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                    children: [
                      if (items.length >= _searchThreshold)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                          child: TextField(
                            controller: _search,
                            decoration: const InputDecoration(
                              hintText: 'Search chats',
                              prefixIcon: Icon(Icons.search),
                            ),
                            onChanged: (value) => setState(() => _query = value),
                          ),
                        ),
                      if (visible.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text('No chats match "$_query".', textAlign: TextAlign.center),
                        ),
                      for (final conversation in visible)
                        _ConversationTile(
                          conversation: conversation,
                          myId: myId,
                          onTap: () => context.push('/chats/${conversation.id}'),
                        ),
                    ],
                  ),
          );
        },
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
    final isDeactivated = user?.isDeactivated ?? false;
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
        opacity: isDeactivated ? 0.5 : 1,
        // Unread chats get a ring so they stand out while scanning the list.
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: unread ? scheme.primary : Colors.transparent, width: 2.5),
          ),
          child: user == null
              ? CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(Icons.groups_2_outlined, color: scheme.onPrimaryContainer),
                )
              : UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 24),
        ),
      ),
      title: Text(
        conversation.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          color: isDeactivated ? scheme.onSurfaceVariant : null,
          fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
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
            style: theme.textTheme.labelSmall?.copyWith(
              color: unread ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: unread ? FontWeight.w800 : null,
            ),
          ),
          const SizedBox(height: 6),
          if (unread)
            Badge(label: Text('${conversation.unreadCount}'), backgroundColor: scheme.primary)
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
