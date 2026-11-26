import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/attachment_picker.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/status_view.dart';
import '../../auth/session_controller.dart';
import '../../calendar/widgets/sessions_banner.dart';
import '../../groups/data/models.dart';
import '../../groups/groups_providers.dart';
import '../../service_tier/service_tier_providers.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../chat_messages_controller.dart';
import '../chat_providers.dart';
import '../data/models.dart';
import '../widgets/chat_list_parts.dart';
import '../widgets/chat_title.dart';
import '../widgets/composer.dart';
import '../widgets/connection_banner.dart';
import '../widgets/icebreaker.dart';
import '../widgets/message_actions_sheet.dart';
import '../widgets/message_attachment.dart';
import '../widgets/message_bubble.dart';
import '../widgets/report_sheet.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId});

  final String conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  late final OpenConversation _openConversation;

  // The composer is either replying to a message, editing one of mine, or neither.
  ChatMessage? _replyingTo;
  ChatMessage? _editing;

  // A file picked to go with the next message.
  PendingAttachment? _attachment;

  ChatMessagesController get _controller => ref.read(chatMessagesProvider(widget.conversationId).notifier);

  @override
  void initState() {
    super.initState();

    _openConversation = ref.read(openConversationProvider.notifier);
    // Set after the first frame; providers can't change while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openConversation.open(widget.conversationId));

    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    final openConversation = _openConversation;
    final conversationId = widget.conversationId;
    Future.microtask(() => openConversation.close(conversationId));
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    // The list is reversed: offset 0 is the newest message, older ones are at the max scroll extent.
    if (_scroll.position.extentAfter < 300) _loadOlder();

    _controller.setAwayFromLatest(_scroll.offset > 400);
  }

  Future<void> _loadOlder() async {
    try {
      await _controller.loadOlder();
    } catch (e) {
      if (mounted) showInfoSnack(context, ApiException.from(e).message);
    }
  }

  void _jumpToLatest() {
    _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  void _useStarter(String text) {
    _input.text = text;
    _input.selection = TextSelection.collapsed(offset: text.length);
    _inputFocus.requestFocus();
  }

  /// A message being replied to or edited may be deleted meanwhile; the composer then lets go of it.
  void _onMessagesChanged(ChatMessagesState? previous, ChatMessagesState next) {
    bool deleted(ChatMessage? message) =>
        message != null && next.messages.any((m) => m.id == message.id && m.isDeleted);

    if (deleted(_replyingTo)) setState(() => _replyingTo = null);
    if (deleted(_editing)) setState(_cancelEditing);
  }

  void _startReply(ChatMessage message) {
    if (_editing != null) _cancelEditing();
    setState(() => _replyingTo = message);
    _inputFocus.requestFocus();
  }

  void _startEdit(ChatMessage message) {
    setState(() {
      _replyingTo = null;
      _editing = message;
    });
    _input.text = message.body;
    _input.selection = TextSelection.collapsed(offset: message.body.length);
    _inputFocus.requestFocus();
  }

  void _cancelEditing() {
    _editing = null;
    _input.clear();
  }

  void _closeComposerBanner() {
    setState(() {
      if (_editing != null) _cancelEditing();
      _replyingTo = null;
    });
  }

  Future<void> _saveEdit() async {
    final editing = _editing;
    final body = _input.text.trim();

    if (editing == null || body.isEmpty) return;

    setState(_cancelEditing);

    if (body == editing.body) return;

    try {
      await _controller.edit(editing, body);
    } catch (e) {
      if (mounted) showInfoSnack(context, 'Couldn\'t edit the message. ${ApiException.from(e).message}');
    }
  }

  Future<void> _delete(ChatMessage message) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Delete message?',
      message: 'It will be removed for everyone in this chat.',
      confirmLabel: 'Delete',
    );

    if (!confirmed || !mounted) return;

    try {
      await _controller.delete(message);
    } catch (e) {
      if (mounted) showInfoSnack(context, 'Couldn\'t delete the message. ${ApiException.from(e).message}');
    }
  }

  Future<void> _toggleReaction(ChatMessage message, ReactionType reaction) async {
    try {
      await _controller.toggleReaction(message, reaction);
    } catch (e) {
      if (mounted) showInfoSnack(context, ApiException.from(e).message);
    }
  }

  /// Sends what's in the composer (or saves the edit in progress), or re-sends a [failed] message.
  Future<void> _send([ChatMessage? failed]) async {
    if (failed == null && _editing != null) return _saveEdit();

    final navigator = Navigator.of(context);
    final Future<void> delivery;

    if (failed != null) {
      delivery = _controller.retry(failed);
    } else {
      final body = _input.text.trim();

      if (body.isEmpty && _attachment == null) return;

      delivery = _controller.send(
        body,
        attachment: _attachment,
        replyTo: _replyingTo == null ? null : MessageReply.of(_replyingTo!),
      );

      _input.clear();
      setState(() {
        _replyingTo = null;
        _attachment = null;
      });
    }

    if (_scroll.hasClients) _jumpToLatest();

    try {
      await delivery;
    } catch (e) {
      if (mounted && !showServiceTierLimit(navigator, e)) {
        showInfoSnack(context, 'Message not sent. ${ApiException.from(e).message}');
      }
    }
  }

  Future<void> _pickAttachment() async {
    try {
      final picked = await pickPhotoOrPdf(context);

      if (picked == null || !mounted) return;

      final maxBytes = await readUploadMaxBytes(ref);

      if (!mounted) return;

      if (maxBytes != null && picked.bytes.length > maxBytes) {
        showUploadTooLarge(Navigator.of(context), maxBytes);
        return;
      }

      if (_editing != null) _closeComposerBanner();
      setState(() => _attachment = PendingAttachment(bytes: picked.bytes, contentType: picked.contentType, fileName: picked.fileName));
      _inputFocus.requestFocus();
    } catch (e) {
      if (mounted) showInfoSnack(context, 'Couldn\'t open that file. ${ApiException.from(e).message}');
    }
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final action = await showMessageActionsSheet(context, message: message, myId: ref.read(sessionProvider).value?.id);

    if (!mounted || action == null) return;

    switch (action) {
      case ReactToMessage(:final reaction):
        unawaited(_toggleReaction(message, reaction));
      case MessageCommand.reply:
        _startReply(message);
      case MessageCommand.copy:
        await Clipboard.setData(ClipboardData(text: message.body));
        if (mounted) showInfoSnack(context, 'Message copied');
      case MessageCommand.edit:
        _startEdit(message);
      case MessageCommand.deleteForEveryone:
        await _delete(message);
      case MessageCommand.report:
        await showReportSheet(
          context,
          title: 'Report message',
          submit: (reason, details) =>
              ref.read(chatRepositoryProvider).report(messageId: message.id, reason: reason, details: details),
        );
      case MessageCommand.retry:
        unawaited(_send(message));
      case MessageCommand.discard:
        _controller.discard(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatMessagesProvider(widget.conversationId));
    ref.listen(chatMessagesProvider(widget.conversationId), _onMessagesChanged);
    final conversationAsync = ref.watch(conversationProvider(widget.conversationId));
    // Until the full conversation arrives, the chats list's copy fills in the header.
    final conversation = conversationAsync.value ??
        ref.watch(conversationsProvider.select(
          (conversations) => conversations.value?.where((c) => c.id == widget.conversationId).firstOrNull,
        ));
    final myId = ref.watch(sessionProvider).value?.id;
    final otherUser = conversation?.otherUser;
    final isGroup = conversation?.isGroup ?? false;
    final group = isGroup ? ref.watch(groupProvider(widget.conversationId)).value : null;
    // A group that answers 404 is one I was removed from or that was deleted.
    final removed = isGroup && conversationAsync.hasError && ApiException.from(conversationAsync.error!).statusCode == 404;

    String nameOf(String userId) {
      if (userId == myId) return 'You';
      if (otherUser?.id == userId) return otherUser!.displayName;

      return group?.members.where((member) => member.userId == userId).firstOrNull?.displayName ?? 'Former member';
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        actions: [
          if (conversation != null && !removed)
            IconButton(
              tooltip: 'Study sessions',
              icon: const Icon(Icons.event_outlined),
              onPressed: () => context.push('/chats/${widget.conversationId}/sessions'),
            ),
          if (isGroup)
            IconButton(
              tooltip: 'Group info',
              icon: const Icon(Icons.info_outline),
              onPressed: () => context.push('/chats/${widget.conversationId}/group'),
            ),
        ],
        title: conversation == null ? null : ChatTitle(conversation: conversation),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ConnectionBanner(),
            if (!removed) SessionsBanner(conversationId: widget.conversationId),
            if (chat.error != null && chat.messages.isNotEmpty) RefreshFailedBanner(onRetry: _controller.loadNewest),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _buildMessages(chat, myId, conversation, group, nameOf)),
                  if (chat.awayFromLatest)
                    Positioned(
                      right: 16,
                      bottom: 12,
                      child: JumpToLatestButton(unseen: chat.unseenNew, onPressed: _jumpToLatest),
                    ),
                ],
              ),
            ),
            if (removed)
              const ChatNotice(text: 'You\'re no longer in this group.')
            else if (otherUser?.isDeactivated ?? false)
              const ChatNotice(text: 'This account is deactivated. You can\'t reply.')
            else
              Composer(
                controller: _input,
                focusNode: _inputFocus,
                onSend: () => _send(),
                onAttach: _editing == null ? _pickAttachment : null,
                hasAttachment: _attachment != null,
                hint: isGroup ? 'Message the group' : 'Message',
                editing: _editing != null,
                attachment: _attachment == null
                    ? null
                    : AttachmentDraft(attachment: _attachment!, onRemove: () => setState(() => _attachment = null)),
                banner: _editing != null
                    ? ComposerBanner(
                        icon: Icons.edit_outlined,
                        title: 'Editing message',
                        text: _editing!.preview,
                        onClose: _closeComposerBanner,
                      )
                    : _replyingTo != null
                        ? ComposerBanner(
                            icon: Icons.reply_rounded,
                            title: _replyingTo!.senderId == myId
                                ? 'Replying to yourself'
                                : 'Replying to ${nameOf(_replyingTo!.senderId)}',
                            text: _replyingTo!.preview,
                            onClose: _closeComposerBanner,
                          )
                        : null,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(ChatMessagesState chat, String? myId, Conversation? conversation, GroupDetail? group, String Function(String) nameOf) {
    final messages = chat.messages;

    if (chat.messages.isEmpty && chat.error != null) {
      return ErrorRetryView(message: chat.error!, onRetry: _controller.loadNewest);
    }

    if (messages.isEmpty) {
      if (!chat.loadedOnce || conversation == null) return const MessagesSkeleton();

      final otherUser = conversation.otherUser;

      if (otherUser == null) {
        return StatusView(
          icon: Icons.groups_2_outlined,
          title: 'Say hi to ${conversation.title}',
          message: 'Everyone in the group will see your message.',
        );
      }

      return Icebreaker(otherUser: otherUser, onStarter: _useStarter);
    }

    // In a direct chat, mark my newest delivered message "Seen" once the other person has read past it.
    String? seenMessageId;

    if (conversation?.isGroup == false && chat.otherReadAt != null) {
      final newestMine = messages.where((m) => m.senderId == myId && m.status == MessageStatus.sent).firstOrNull;

      if (newestMine != null && !chat.otherReadAt!.isBefore(newestMine.createdAt)) seenMessageId = newestMine.id;
    }

    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: messages.length + (chat.hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == messages.length) {
          if (chat.olderFailed) {
            return Center(
              child: TextButton(onPressed: _loadOlder, child: const Text('Couldn\'t load older messages. Retry')),
            );
          }

          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final message = messages[index];
        final older = index + 1 < messages.length ? messages[index + 1] : null;
        final startsDay = older == null || !DateUtils.isSameDay(older.createdAt, message.createdAt);
        // Consecutive messages from the same person sit closer together.
        final startsGroup = startsDay || older.senderId != message.senderId;
        final mine = message.senderId == myId;
        final sender = group?.members.where((member) => member.userId == message.senderId).firstOrNull;

        return Column(
          children: [
            if (startsDay) DaySeparator(day: message.createdAt),
            Padding(
              padding: EdgeInsets.only(top: startsGroup ? 10 : 2),
              child: MessageBubble(
                message: message,
                mine: mine,
                senderName: group != null && !mine && startsGroup ? sender?.displayName ?? 'Former member' : null,
                senderColor: senderColor(message.senderId),
                myId: myId,
                replyName: message.replyTo == null ? null : nameOf(message.replyTo!.senderId),
                onRetry: message.status == MessageStatus.failed ? () => _send(message) : null,
                onLongPress: message.isDeleted ? null : () => _showMessageActions(message),
                onReactionTap: (reaction) => _toggleReaction(message, reaction),
                uploadProgress: chat.uploadProgress[message.id],
                leading: group == null || mine
                    ? null
                    : startsGroup
                        ? UserAvatar(name: sender?.displayName ?? '?', url: sender?.avatarUrl, radius: 16)
                        : const SizedBox(width: 32),
              ),
            ),
            if (message.id == seenMessageId)
              Padding(
                padding: const EdgeInsets.only(top: 2, right: 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Seen',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
