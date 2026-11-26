import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/widgets/brand.dart';
import '../../discover/data/models.dart' show ProfilePreview;
import '../data/models.dart';

/// The app bar title of a chat: the group's photo and size, or the other person, opening their details on tap.
class ChatTitle extends StatelessWidget {
  const ChatTitle({super.key, required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nameStyle = theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);

    if (conversation.isGroup) {
      return InkWell(
        onTap: () => context.push('/chats/${conversation.id}/group'),
        child: Row(
          children: [
            GroupAvatar(size: 42, url: conversation.photoUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(conversation.title, overflow: TextOverflow.ellipsis, style: nameStyle),
                  Text(
                    '${conversation.memberCount} members',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final otherUser = conversation.otherUser;

    if (otherUser == null) return const SizedBox.shrink();

    return InkWell(
      onTap: otherUser.isDeactivated
          ? null
          : () => context.push(
                '/discover/${otherUser.id}',
                extra: ProfilePreview(displayName: otherUser.displayName, avatarUrl: otherUser.avatarUrl),
              ),
      child: Row(
        children: [
          UserAvatar(name: otherUser.displayName, url: otherUser.avatarUrl, radius: 21),
          const SizedBox(width: 12),
          Expanded(child: Text(otherUser.displayName, overflow: TextOverflow.ellipsis, style: nameStyle)),
        ],
      ),
    );
  }
}
