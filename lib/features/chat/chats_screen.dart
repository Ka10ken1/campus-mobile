import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../connections/connections_providers.dart';
import 'chat_providers.dart';
import 'connection_banner.dart';
import 'models.dart';
import 'time_format.dart';

// Below this many chats a search field is more clutter than help.
const _searchThreshold = 6;

enum _ChatFilter { all, groups, unread }

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _search = TextEditingController();
  var _query = '';
  var _filter = _ChatFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conversations = ref.watch(conversationsProvider);
    final myId = ref.watch(sessionProvider).value?.id;
    final unreadCount = ref.watch(unreadChatsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  Expanded(child: Text('Chats', style: theme.textTheme.headlineMedium)),
                  FilledButton.tonalIcon(
                    onPressed: () => context.push('/chats/new-group'),
                    icon: const Icon(Icons.group_add_outlined, size: 20),
                    label: const Text('New group'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                      shape: const StadiumBorder(),
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: AppColors.irisDeep,
                      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const ConnectionBanner(),
            const _RequestsBanner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (filter, label) in [
                    (_ChatFilter.all, 'All'),
                    (_ChatFilter.groups, 'Groups'),
                    (_ChatFilter.unread, unreadCount > 0 ? 'Unread $unreadCount' : 'Unread'),
                  ]) ...[
                    FilterChip(
                      label: Text(label),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: AsyncSwitcher(
                value: conversations,
                loading: () => const SkeletonList(avatarSize: 56, padding: EdgeInsets.fromLTRB(8, 4, 8, 24)),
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
                  final visible = items.where((x) {
                    final matchesFilter = switch (_filter) {
                      _ChatFilter.all => true,
                      _ChatFilter.groups => x.isGroup,
                      _ChatFilter.unread => x.unreadCount > 0,
                    };

                    return matchesFilter && (query.isEmpty || x.title.toLowerCase().contains(query));
                  }).toList();

                  return RefreshIndicator(
                    onRefresh: () => ref.read(conversationsProvider.notifier).refresh(),
                    child: items.isEmpty
                        ? const _EmptyChats()
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                            children: [
                              if (items.length >= _searchThreshold)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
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
                                  child: Column(
                                    children: [
                                      Text(
                                        query.isNotEmpty
                                            ? 'No chats match "$_query".'
                                            : switch (_filter) {
                                                _ChatFilter.groups => 'No groups yet. Start one with your connections.',
                                                _ChatFilter.unread => 'You\'re all caught up.',
                                                _ChatFilter.all => 'No chats yet.',
                                              },
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (query.isEmpty && _filter == _ChatFilter.groups) ...[
                                        const SizedBox(height: 12),
                                        OutlinedButton(
                                          onPressed: () => context.push('/chats/new-group'),
                                          child: const Text('Create a group'),
                                        ),
                                      ],
                                    ],
                                  ),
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
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestsBanner extends ConsumerWidget {
  const _RequestsBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(incomingRequestsProvider).value ?? const [];

    if (requests.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Material(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/profile/connections'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                SizedBox(
                  width: 34 + (requests.length > 1 ? 24 : 0),
                  height: 34,
                  child: Stack(
                    children: [
                      for (final (index, request) in requests.take(2).indexed)
                        Positioned(
                          left: index * 24.0,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(color: scheme.secondaryContainer, shape: BoxShape.circle),
                            child: UserAvatar(name: request.displayName, url: request.avatarUrl, radius: 15),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    requests.length == 1 ? '1 person wants to connect' : '${requests.length} people want to connect',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  'Review',
                  style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSecondaryContainer),
                ),
                Icon(Icons.chevron_right, color: scheme.onSecondaryContainer),
              ],
            ),
          ),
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
    final isDeactivated = user?.isDeactivated ?? false;
    final lastMessage = conversation.lastMessage;
    final unread = conversation.unreadCount > 0;
    final preview = switch (lastMessage) {
      null => conversation.isGroup ? 'No messages yet' : '',
      ChatMessage(isDeleted: true) => lastMessage.senderId == myId ? 'You deleted a message' : 'Message deleted',
      _ => lastMessage.senderId == myId ? 'You: ${lastMessage.preview}' : lastMessage.preview,
    };

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      leading: Opacity(
        opacity: isDeactivated ? 0.5 : 1,
        child: user == null
            ? GroupAvatar(size: 56, url: conversation.photoUrl)
            : UserAvatar(name: user.displayName, url: user.avatarUrl, radius: 28),
      ),
      title: Text(
        conversation.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(
          color: isDeactivated ? scheme.onSurfaceVariant : null,
          fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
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
              color: unread ? AppColors.irisDeep : scheme.onSurfaceVariant,
              fontWeight: unread ? FontWeight.w800 : null,
            ),
          ),
          const SizedBox(height: 6),
          if (unread)
            Semantics(
              label: '${conversation.unreadCount} unread',
              child: Badge(
                label: Text(conversation.unreadCount > 99 ? '99+' : '${conversation.unreadCount}'),
                backgroundColor: scheme.primary,
              ),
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
        const SizedBox(height: 12),
        Center(
          child: OutlinedButton(
            onPressed: () => context.push('/chats/new-group'),
            child: const Text('Create a group'),
          ),
        ),
      ],
    );
  }
}
