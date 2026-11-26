import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../core/utils/time_format.dart';
import '../data/models.dart';
import 'message_attachment.dart';
import 'reaction_icons.dart';

const _senderColors = [AppColors.irisDeep, Color(0xFF0B6B62), Color(0xFFA3243B), Color(0xFF8A5300)];

Color senderColor(String userId) => _senderColors[userId.codeUnits.fold(0, (sum, unit) => sum + unit) % _senderColors.length];

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.myId,
    this.senderName,
    this.senderColor,
    this.replyName,
    this.leading,
    this.onRetry,
    this.onLongPress,
    this.onReactionTap,
    this.uploadProgress,
  });

  final ChatMessage message;
  final bool mine;
  final String? myId;
  final String? senderName;
  final Color? senderColor;

  /// Who wrote the message this one replies to ("You" for me).
  final String? replyName;

  /// Group chats put the sender's avatar (or a spacer) beside their messages.
  final Widget? leading;

  /// Set for a message that failed to send; tapping it tries again.
  final VoidCallback? onRetry;
  final VoidCallback? onLongPress;
  final ValueChanged<ReactionType>? onReactionTap;

  /// How much of the attachment has uploaded while the message is sending; null when unknown.
  final double? uploadProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = mine ? Colors.white : AppColors.ink;
    final muted = foreground.withValues(alpha: 0.85);
    final width = MediaQuery.sizeOf(context).width;

    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width * (leading == null ? 0.78 : 0.7)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: mine ? AppColors.iris : Colors.white,
          border: mine ? null : Border.all(color: theme.colorScheme.outlineVariant),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(mine ? 20 : 6),
            bottomRight: Radius.circular(mine ? 6 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (senderName != null)
              Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    senderName!,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: senderColor ?? AppColors.irisDeep,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            if (message.replyTo != null && !message.isDeleted)
              ReplyPreview(reply: message.replyTo!, name: replyName ?? '', mine: mine),
            if (!message.isDeleted && (message.attachment != null || message.pendingAttachment != null))
              MessageAttachmentView(message: message, mine: mine, uploadProgress: uploadProgress),
            if (message.isDeleted || message.body.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: message.isDeleted
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.block, size: 16, color: muted),
                        const SizedBox(width: 6),
                        Text(
                          mine ? 'You deleted this message' : 'This message was deleted',
                          style: theme.textTheme.bodyLarge?.copyWith(color: muted, fontStyle: FontStyle.italic),
                        ),
                      ],
                    )
                  : Text(message.body, style: theme.textTheme.bodyLarge?.copyWith(color: foreground)),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.status == MessageStatus.sending) ...[
                  Icon(Icons.schedule, size: 12, color: muted),
                  const SizedBox(width: 4),
                ],
                Text(
                  message.isEdited && !message.isDeleted
                      ? 'edited · ${formatTime(message.createdAt)}'
                      : formatTime(message.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(color: muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    final who = mine ? 'You' : (senderName ?? 'Them');
    final status = switch (message.status) {
      MessageStatus.sending => ', sending',
      MessageStatus.failed => ', not sent, double tap to try again',
      MessageStatus.sent => '',
    };
    final attachmentName = message.attachment?.fileName ?? message.pendingAttachment?.fileName;
    final file = message.isDeleted || (message.attachment == null && message.pendingAttachment == null)
        ? ''
        : message.preview == message.body
            ? '${attachmentLabel(message.attachment?.contentType ?? message.pendingAttachment!.contentType)}${attachmentName == null ? '' : ' $attachmentName'}, '
            : '';
    final text = message.isDeleted ? 'message deleted' : '$file${message.preview}';
    final reply = message.replyTo == null || message.isDeleted ? '' : ', replying to $replyName';
    final edited = message.isEdited && !message.isDeleted ? ', edited' : '';

    final tappable = Semantics(
      label: '$who at ${formatTime(message.createdAt)}$reply$edited: $text$status',
      excludeSemantics: true,
      onTap: onRetry,
      onLongPress: onLongPress,
      child: GestureDetector(onTap: onRetry, onLongPress: onLongPress, child: bubble),
    );

    final reactions = message.reactions.isEmpty || message.isDeleted
        ? null
        : MessageReactions(message: message, myId: myId, onTap: onReactionTap);

    final failedNotice = message.status == MessageStatus.failed
        ? Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: Text(
              'Not sent · Tap to retry',
              style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error, fontWeight: FontWeight.w700),
            ),
          )
        : null;

    if (mine) {
      return Align(
        alignment: Alignment.centerRight,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [tappable, ?reactions, ?failedNotice]),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [tappable, ?reactions]),
        ],
      ),
    );
  }
}

/// The quoted message at the top of a reply.
class ReplyPreview extends StatelessWidget {
  const ReplyPreview({super.key, required this.reply, required this.name, required this.mine});

  final MessageReply reply;
  final String name;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = mine ? Colors.white : AppColors.ink;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: mine ? Colors.white.withValues(alpha: 0.16) : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: mine ? Colors.white : AppColors.iris, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
          ),
          Text(
            reply.isDeleted ? 'Deleted message' : reply.preview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: foreground.withValues(alpha: 0.85),
              fontStyle: reply.isDeleted ? FontStyle.italic : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The reactions under a message, one pill per reaction; tapping one adds or takes back mine.
class MessageReactions extends StatelessWidget {
  const MessageReactions({super.key, required this.message, required this.myId, this.onTap});

  final ChatMessage message;
  final String? myId;
  final ValueChanged<ReactionType>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final myReaction = message.reactionOf(myId);

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final (reaction, count) in message.reactionCounts)
            Semantics(
              container: true,
              button: true,
              selected: reaction == myReaction,
              label: '${reaction.label}, $count ${count == 1 ? 'person' : 'people'}',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onTap == null ? null : () => onTap!(reaction),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 28, minWidth: 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: reaction == myReaction ? theme.colorScheme.primaryContainer : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: reaction == myReaction ? AppColors.iris : theme.colorScheme.outlineVariant,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ReactionIcon(reaction, size: 16),
                      if (count > 1) ...[
                        const SizedBox(width: 4),
                        Text('$count', style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                      ],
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

/// One of the reactions at the top of the message menu.
class ReactionChoice extends StatelessWidget {
  const ReactionChoice({super.key, required this.reaction, required this.selected, required this.onTap});

  final ReactionType reaction;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: selected ? 'Remove ${reaction.label} reaction' : 'React with ${reaction.label}',
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Ink(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
          ),
          child: Center(child: ReactionIcon(reaction, size: 26)),
        ),
      ),
    );
  }
}

class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            formatDay(day),
            style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer),
          ),
        ),
      ),
    );
  }
}
