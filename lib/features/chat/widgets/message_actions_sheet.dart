import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../data/models.dart';
import 'message_bubble.dart';

/// What the user chose to do with a message: a reaction, or one of the [MessageCommand]s.
sealed class MessageAction {}

/// Picked [reaction] (or tapped the one already theirs, to take it back).
final class ReactToMessage implements MessageAction {
  const ReactToMessage(this.reaction);

  final ReactionType reaction;
}

enum MessageCommand implements MessageAction {
  reply,
  copy,
  edit,

  /// Delete a sent message of mine for everyone in the chat.
  deleteForEveryone,
  report,

  /// Re-send a message that failed.
  retry,

  /// Drop a failed message that was never delivered.
  discard,
}

/// The long-press menu for a message: reactions, then the actions that apply to it.
/// Returns null when dismissed.
Future<MessageAction?> showMessageActionsSheet(BuildContext context, {required ChatMessage message, required String? myId}) {
  final mine = message.senderId == myId;
  final sent = message.status == MessageStatus.sent;
  final myReaction = message.reactionOf(myId);

  ListTile item(BuildContext context, IconData icon, String label, MessageCommand command, {Color? color}) => ListTile(
        leading: Icon(icon, color: color),
        title: Text(label, style: color == null ? null : TextStyle(color: color)),
        onTap: () => Navigator.pop(context, command),
      );

  return showModalBottomSheet<MessageAction>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (sent)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final reaction in ReactionType.values)
                    ReactionChoice(
                      reaction: reaction,
                      selected: reaction == myReaction,
                      onTap: () => Navigator.pop(context, ReactToMessage(reaction)),
                    ),
                ],
              ),
            ),
          if (sent) item(context, Icons.reply_rounded, 'Reply', MessageCommand.reply),
          if (message.body.isNotEmpty) item(context, Icons.copy_outlined, 'Copy', MessageCommand.copy),
          if (mine && sent) ...[
            item(context, Icons.edit_outlined, 'Edit', MessageCommand.edit),
            item(context, Icons.delete_outline, 'Delete for everyone', MessageCommand.deleteForEveryone, color: AppColors.danger),
          ],
          if (!mine) item(context, Icons.flag_outlined, 'Report', MessageCommand.report),
          if (message.status == MessageStatus.failed) ...[
            item(context, Icons.refresh, 'Try again', MessageCommand.retry),
            item(context, Icons.delete_outline, 'Delete', MessageCommand.discard),
          ],
        ],
      ),
    ),
  );
}
