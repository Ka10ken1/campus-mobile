import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../calendar/sessions_banner.dart';
import '../discover/models.dart' show ProfilePreview;
import '../files/content_types.dart';
import '../files/files_repository.dart';
import '../groups/groups_providers.dart';
import '../groups/models.dart';
import '../service_tier/limit_dialog.dart';
import '../service_tier/service_tier_providers.dart';
import 'chat_providers.dart';
import 'chat_repository.dart';
import 'connection_banner.dart';
import 'icebreaker.dart';
import 'models.dart';
import 'reaction_icons.dart';
import 'report_sheet.dart';
import 'time_format.dart';

const _photoMaxSide = 2048.0;
const _photoQuality = 85;

final _conversationProvider = FutureProvider.autoDispose.family<Conversation, String>((ref, id) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.groupChanged.where((changed) => changed == id)]);

  return ref.watch(chatRepositoryProvider).getConversation(id);
});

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
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final OpenConversation _openConversation;
  late final Map<String, List<ChatMessage>> _messageCache;
  Timer? _markReadDebounce;

  // Newest first, matching the reversed list.
  var _messages = <ChatMessage>[];
  var _hasMore = true;
  var _loading = false;
  var _loadedOnce = false;
  // Shown from the cache until the first page arrives, which then replaces it.
  var _fromCache = false;
  var _olderFailed = false;
  var _nextLocalId = 0;
  String? _error;

  // The composer is either replying to a message, editing one of mine, or neither.
  ChatMessage? _replyingTo;
  ChatMessage? _editing;

  // A file picked to go with the next message.
  PendingAttachment? _attachment;

  // When the other person last read this chat during this session (direct chats only).
  DateTime? _otherReadAt;

  // Scrolled away from the newest message, and how many arrived since.
  var _awayFromLatest = false;
  var _unseenNew = 0;

  @override
  void initState() {
    super.initState();

    _openConversation = ref.read(openConversationProvider.notifier);
    // Set after the first frame; providers can't change while the tree is building.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openConversation.open(widget.conversationId));

    final realtime = ref.read(chatRealtimeProvider);
    _subscriptions
      ..add(realtime.messages.listen(_onMessage))
      ..add(realtime.messageUpdates.listen(_onMessageUpdated))
      ..add(realtime.reads.listen(_onRead))
      ..add(realtime.resynced.listen((_) => _loadNewest()));

    _messageCache = ref.read(chatMessageCacheProvider);
    final cached = _messageCache[widget.conversationId];

    if (cached != null) {
      _messages = cached;
      _fromCache = true;
    }

    _scroll.addListener(_onScroll);
    _loadNewest();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _markReadDebounce?.cancel();
    _messageCache[widget.conversationId] =
        _messages.where((m) => m.status == MessageStatus.sent).take(ChatRepository.pageSize).toList();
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

    final away = _scroll.offset > 400;

    if (away != _awayFromLatest) {
      setState(() {
        _awayFromLatest = away;
        if (!away) _unseenNew = 0;
      });

      // Messages that arrived while scrolled up count as read once the user is back at the bottom.
      if (!away) _markRead();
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

  Future<void> _loadNewest() async {
    try {
      final page = await ref.read(chatRepositoryProvider).getMessages(widget.conversationId);

      if (!mounted) return;

      setState(() {
        if (_fromCache) {
          // The cached copy may be stale, so the fresh page replaces it; only unsent local messages stay.
          _messages = _merge(page.items, _messages.where((m) => m.status != MessageStatus.sent).toList());
          _hasMore = page.hasMore;
          _fromCache = false;
        } else {
          _messages = _merge(page.items, _messages);
          // Only trust hasMore on first load; afterwards older pages are already loaded or loading.
          if (_messages.length == page.items.length) _hasMore = page.hasMore;
        }

        _loadedOnce = true;
        _error = null;
      });

      _markRead();
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _loadOlder() async {
    if (_loading || _fromCache || !_hasMore || !_messages.any((m) => m.status == MessageStatus.sent)) return;

    setState(() {
      _loading = true;
      _olderFailed = false;
    });

    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .getMessages(widget.conversationId, before: _messages.where((m) => m.status == MessageStatus.sent).last.id);

      if (!mounted) return;

      setState(() {
        _messages = _merge(_messages, page.items);
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _olderFailed = true);
        showInfoSnack(context, ApiException.from(e).message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onRead(ConversationRead read) {
    if (read.conversationId != widget.conversationId) return;
    if (read.userId == ref.read(sessionProvider).value?.id) return;

    setState(() => _otherReadAt = read.readAt);
  }

  void _onMessage(ChatMessage message) {
    if (message.conversationId != widget.conversationId) return;

    final fromOther = message.senderId != ref.read(sessionProvider).value?.id;

    setState(() {
      // The hub can echo my own message before the send call returns; drop the local "sending" copy.
      final remaining = fromOther
          ? _messages
          : _messages
              .where((m) => !(m.status == MessageStatus.sending &&
                  m.body == message.body &&
                  m.pendingAttachment?.uploadedFileId == message.attachment?.fileId))
              .toList();

      _messages = _merge([message], remaining);
      if (fromOther && _awayFromLatest) _unseenNew++;
    });

    // While scrolled up the user hasn't seen it yet; it's marked read when they return to the bottom.
    if (fromOther && !_awayFromLatest) _markRead();
  }

  void _onMessageUpdated(ChatMessage message) {
    if (message.conversationId != widget.conversationId) return;
    if (!_messages.any((m) => m.id == message.id || m.replyTo?.id == message.id)) return;

    _replace(message);
  }

  /// Puts the server's latest copy of [updated] in the list, and refreshes the previews of replies to it.
  void _replace(ChatMessage updated) {
    setState(() {
      _messages = [
        for (final m in _messages)
          if (m.id == updated.id)
            updated
          else if (m.replyTo?.id == updated.id)
            m.copyWith(replyTo: MessageReply.of(updated))
          else
            m,
      ];

      if (updated.isDeleted && _replyingTo?.id == updated.id) _replyingTo = null;
      if (updated.isDeleted && _editing?.id == updated.id) _cancelEditing();
    });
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
      final updated = await ref.read(chatRepositoryProvider).editMessage(widget.conversationId, editing.id, body);

      if (mounted) _replace(updated);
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
      final updated = await ref.read(chatRepositoryProvider).deleteMessage(widget.conversationId, message.id);

      if (mounted) _replace(updated);
    } catch (e) {
      if (mounted) showInfoSnack(context, 'Couldn\'t delete the message. ${ApiException.from(e).message}');
    }
  }

  /// Picks [reaction] as mine, or takes it back if it's already mine. Shown at once, undone if it fails.
  Future<void> _toggleReaction(ChatMessage message, ReactionType reaction) async {
    final myId = ref.read(sessionProvider).value?.id;

    if (myId == null) return;

    final removing = message.reactionOf(myId) == reaction;

    _replace(message.copyWith(reactions: [
      ...message.reactions.where((r) => r.userId != myId),
      if (!removing) MessageReaction(reaction: reaction, userId: myId),
    ]));

    try {
      final repository = ref.read(chatRepositoryProvider);
      final updated = removing
          ? await repository.removeReaction(widget.conversationId, message.id)
          : await repository.setReaction(widget.conversationId, message.id, reaction);

      if (mounted) _replace(updated);
    } catch (e) {
      if (!mounted) return;

      _replace(message);
      showInfoSnack(context, ApiException.from(e).message);
    }
  }

  void _markRead() {
    ref.read(conversationsProvider.notifier).markReadLocally(widget.conversationId);

    // Bursts of incoming messages only need one read call.
    _markReadDebounce?.cancel();
    _markReadDebounce = Timer(const Duration(milliseconds: 500), () {
      ref.read(chatRepositoryProvider).markRead(widget.conversationId).ignore();
    });
  }

  /// Sends the text in the composer, or re-sends a failed message. The message shows up straight away
  /// as "sending" and turns into a tap-to-retry bubble if it can't be delivered.
  Future<void> _send([ChatMessage? failed]) async {
    if (failed == null && _editing != null) return _saveEdit();

    final body = failed?.body ?? _input.text.trim();
    final attachment = failed?.pendingAttachment ?? _attachment;
    final myId = ref.read(sessionProvider).value?.id;

    if ((body.isEmpty && attachment == null) || myId == null) return;

    final replyTo = failed?.replyTo ?? (_replyingTo == null ? null : MessageReply.of(_replyingTo!));

    var local = failed?.copyWith(status: MessageStatus.sending) ??
        ChatMessage(
          id: 'local-${_nextLocalId++}',
          conversationId: widget.conversationId,
          senderId: myId,
          body: body,
          createdAt: DateTime.now(),
          status: MessageStatus.sending,
          replyTo: replyTo,
          pendingAttachment: attachment,
        );

    if (failed == null) _input.clear();

    setState(() {
      _messages = _merge([local], _messages);
      if (failed == null) {
        _replyingTo = null;
        _attachment = null;
      }
    });
    if (_scroll.hasClients) _jumpToLatest();

    try {
      var pending = local.pendingAttachment;

      if (pending != null && pending.uploadedFileId == null) {
        final fileId = await ref.read(filesRepositoryProvider).upload(
              bytes: pending.bytes,
              contentType: pending.contentType,
              fileName: pending.fileName,
            );

        // Remembered so that trying again doesn't upload the file a second time.
        pending = pending.uploaded(fileId);
        local = local.copyWith(pendingAttachment: pending);
      }

      final sent = await ref.read(chatRepositoryProvider).sendMessage(
            widget.conversationId,
            body,
            replyToMessageId: replyTo?.id,
            attachmentFileId: pending?.uploadedFileId,
          );

      if (!mounted) return;

      setState(() => _messages = _merge([sent], _messages.where((m) => m.id != local.id).toList()));
    } catch (e) {
      if (!mounted) return;

      setState(() => _messages = _merge([local.copyWith(status: MessageStatus.failed)], _messages));
      if (!showServiceTierLimit(Navigator.of(context), e)) showInfoSnack(context, 'Message not sent. ${ApiException.from(e).message}');
    }
  }

  Future<void> _pickAttachment() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Photo from gallery'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF document'),
              onTap: () => Navigator.pop(context, 'pdf'),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    try {
      final PendingAttachment? picked;

      if (source == 'pdf') {
        final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);

        picked = file == null
            ? null
            : PendingAttachment(bytes: await file.xFile.readAsBytes(), contentType: pdfContentType, fileName: file.name);
      } else {
        final image = await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: _photoMaxSide,
          maxHeight: _photoMaxSide,
          imageQuality: _photoQuality,
        );
        final contentType = image == null ? null : contentTypeOf(image.name);

        if (image != null && (contentType == null || contentType == pdfContentType)) {
          if (mounted) showInfoSnack(context, 'Choose a JPEG, PNG or WebP photo.');
          return;
        }

        picked = image == null
            ? null
            : PendingAttachment(bytes: await image.readAsBytes(), contentType: contentType!, fileName: image.name);
      }

      if (picked == null || !mounted) return;

      final maxBytes = await _uploadMaxBytes();

      if (!mounted) return;

      if (maxBytes != null && picked.bytes.length > maxBytes) {
        showUploadTooLarge(Navigator.of(context), maxBytes);
        return;
      }

      if (_editing != null) _closeComposerBanner();
      setState(() => _attachment = picked);
      _inputFocus.requestFocus();
    } catch (e) {
      if (mounted) showInfoSnack(context, 'Couldn\'t open that file. ${ApiException.from(e).message}');
    }
  }

  /// The user's upload limit, or null if it can't be loaded; the API checks the size again either way.
  Future<int?> _uploadMaxBytes() async {
    try {
      return (await ref.read(serviceTierProvider.future))?.uploadMaxBytes;
    } catch (_) {
      return null;
    }
  }

  void _discard(ChatMessage message) {
    setState(() => _messages = _messages.where((m) => m.id != message.id).toList());
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final myId = ref.read(sessionProvider).value?.id;
    final mine = message.senderId == myId;
    final sent = message.status == MessageStatus.sent;
    final myReaction = message.reactionOf(myId);

    final action = await showModalBottomSheet<String>(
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
                      _ReactionChoice(
                        reaction: reaction,
                        selected: reaction == myReaction,
                        onTap: () => Navigator.pop(context, 'react:${reaction.name}'),
                      ),
                  ],
                ),
              ),
            if (sent)
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () => Navigator.pop(context, 'reply'),
              ),
            if (message.body.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: const Text('Copy'),
                onTap: () => Navigator.pop(context, 'copy'),
              ),
            if (mine && sent) ...[
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.danger),
                title: const Text('Delete for everyone', style: TextStyle(color: AppColors.danger)),
                onTap: () => Navigator.pop(context, 'delete-sent'),
              ),
            ],
            if (!mine)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report'),
                onTap: () => Navigator.pop(context, 'report'),
              ),
            if (message.status == MessageStatus.failed) ...[
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Try again'),
                onTap: () => Navigator.pop(context, 'retry'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Delete'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;

    if (action.startsWith('react:')) {
      unawaited(_toggleReaction(message, ReactionType.values.byName(action.substring('react:'.length))));
      return;
    }

    switch (action) {
      case 'reply':
        _startReply(message);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.body));
        if (mounted) showInfoSnack(context, 'Message copied');
      case 'edit':
        _startEdit(message);
      case 'delete-sent':
        await _delete(message);
      case 'report':
        await showReportSheet(
          context,
          title: 'Report message',
          submit: (reason, details) =>
              ref.read(chatRepositoryProvider).report(messageId: message.id, reason: reason, details: details),
        );
      case 'retry':
        unawaited(_send(message));
      case 'delete':
        _discard(message);
    }
  }

  /// Combines two lists of messages, dropping duplicates (the sender also receives their own message
  /// from the hub) and keeping newest first.
  static List<ChatMessage> _merge(List<ChatMessage> a, List<ChatMessage> b) {
    final byId = {for (final message in [...b, ...a]) message.id: message};

    // Messages still being sent, or that failed, stay at the newest end however their clock compares.
    int rank(ChatMessage message) => message.status == MessageStatus.sent ? 0 : 1;

    return byId.values.toList()
      ..sort((x, y) {
        final byRank = rank(y).compareTo(rank(x));

        return byRank != 0 ? byRank : y.createdAt.compareTo(x.createdAt);
      });
  }

  @override
  Widget build(BuildContext context) {
    final conversationAsync = ref.watch(_conversationProvider(widget.conversationId));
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
        title: conversation == null
            ? null
            : isGroup
                ? InkWell(
                    onTap: () => context.push('/chats/${widget.conversationId}/group'),
                    child: Row(
                      children: [
                        GroupAvatar(size: 42, url: conversation.photoUrl),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                conversation.title,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              Text(
                                '${conversation.memberCount} members',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                : otherUser == null
                    ? null
                    : InkWell(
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
                            Expanded(
                              child: Text(
                                otherUser.displayName,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const ConnectionBanner(),
            if (!removed) SessionsBanner(conversationId: widget.conversationId),
            if (_error != null && _messages.isNotEmpty)
              Material(
                color: Theme.of(context).colorScheme.errorContainer,
                child: InkWell(
                  onTap: _loadNewest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.refresh, size: 18, color: Theme.of(context).colorScheme.onErrorContainer),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Couldn\'t refresh. Tap to retry.',
                            style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(child: _buildMessages(myId, conversation, group, nameOf)),
                  if (_awayFromLatest)
                    Positioned(
                      right: 16,
                      bottom: 12,
                      child: _JumpToLatest(unseen: _unseenNew, onPressed: _jumpToLatest),
                    ),
                ],
              ),
            ),
            if (removed)
              const _Notice(text: 'You\'re no longer in this group.')
            else if (otherUser?.isDeactivated ?? false)
              const _Notice(text: 'This account is deactivated. You can\'t reply.')
            else
              _Composer(
                controller: _input,
                focusNode: _inputFocus,
                onSend: () => _send(),
                onAttach: _editing == null ? _pickAttachment : null,
                hasAttachment: _attachment != null,
                hint: isGroup ? 'Message the group' : 'Message',
                editing: _editing != null,
                attachment: _attachment == null
                    ? null
                    : _AttachmentDraft(attachment: _attachment!, onRemove: () => setState(() => _attachment = null)),
                banner: _editing != null
                    ? _ComposerBanner(
                        icon: Icons.edit_outlined,
                        title: 'Editing message',
                        text: _editing!.preview,
                        onClose: _closeComposerBanner,
                      )
                    : _replyingTo != null
                        ? _ComposerBanner(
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

  Widget _buildMessages(String? myId, Conversation? conversation, GroupDetail? group, String Function(String) nameOf) {
    if (_messages.isEmpty && _error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _loadNewest, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      if (!_loadedOnce || conversation == null) return const _MessagesSkeleton();

      final otherUser = conversation.otherUser;

      if (otherUser == null) return _EmptyGroup(name: conversation.title);

      return Icebreaker(otherUser: otherUser, onStarter: _useStarter);
    }

    // In a direct chat, mark my newest delivered message "Seen" once the other person has read past it.
    String? seenMessageId;

    if (conversation?.isGroup == false && _otherReadAt != null) {
      final newestMine = _messages.where((m) => m.senderId == myId && m.status == MessageStatus.sent).firstOrNull;

      if (newestMine != null && !_otherReadAt!.isBefore(newestMine.createdAt)) seenMessageId = newestMine.id;
    }

    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: _messages.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          if (_olderFailed) {
            return Center(
              child: TextButton(onPressed: _loadOlder, child: const Text('Couldn\'t load older messages. Retry')),
            );
          }

          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final message = _messages[index];
        final older = index + 1 < _messages.length ? _messages[index + 1] : null;
        final startsDay = older == null || !DateUtils.isSameDay(older.createdAt, message.createdAt);
        // Consecutive messages from the same person sit closer together.
        final startsGroup = startsDay || older.senderId != message.senderId;
        final mine = message.senderId == myId;
        final sender = group?.members.where((member) => member.userId == message.senderId).firstOrNull;

        return Column(
          children: [
            if (startsDay) _DaySeparator(day: message.createdAt),
            Padding(
              padding: EdgeInsets.only(top: startsGroup ? 10 : 2),
              child: _Bubble(
                message: message,
                mine: mine,
                senderName: group != null && !mine && startsGroup ? sender?.displayName ?? 'Former member' : null,
                senderColor: _senderColor(message.senderId),
                myId: myId,
                replyName: message.replyTo == null ? null : nameOf(message.replyTo!.senderId),
                onRetry: message.status == MessageStatus.failed ? () => _send(message) : null,
                onLongPress: message.isDeleted ? null : () => _showMessageActions(message),
                onReactionTap: (reaction) => _toggleReaction(message, reaction),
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

const _senderColors = [AppColors.irisDeep, Color(0xFF0B6B62), Color(0xFFA3243B), Color(0xFF8A5300)];

Color _senderColor(String userId) => _senderColors[userId.codeUnits.fold(0, (sum, unit) => sum + unit) % _senderColors.length];

class _Bubble extends StatelessWidget {
  const _Bubble({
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
              _ReplyPreview(reply: message.replyTo!, name: replyName ?? '', mine: mine),
            if (!message.isDeleted && (message.attachment != null || message.pendingAttachment != null))
              _AttachmentView(message: message, mine: mine),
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
        : _Reactions(message: message, myId: myId, onTap: onReactionTap);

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
class _ReplyPreview extends StatelessWidget {
  const _ReplyPreview({required this.reply, required this.name, required this.mine});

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
class _Reactions extends StatelessWidget {
  const _Reactions({required this.message, required this.myId, this.onTap});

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
class _ReactionChoice extends StatelessWidget {
  const _ReactionChoice({required this.reaction, required this.selected, required this.onTap});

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

/// The photo or document in a message: a preview for photos, a file row for PDFs.
class _AttachmentView extends StatelessWidget {
  const _AttachmentView({required this.message, required this.mine});

  final ChatMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final attachment = message.attachment;
    final pending = message.pendingAttachment;
    final isImage = attachment?.isImage ?? pending!.isImage;

    final content = isImage ? _photo(context, attachment, pending) : _document(context, attachment, pending);

    return Padding(padding: EdgeInsets.only(bottom: message.body.isEmpty ? 2 : 6), child: content);
  }

  Widget _photo(BuildContext context, MessageAttachment? attachment, PendingAttachment? pending) {
    final placeholder = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_outlined, size: 40)),
    );

    final image = pending != null
        ? Image.memory(pending.bytes, fit: BoxFit.cover)
        : attachment?.url == null
            ? placeholder
            : Image.network(
                attachment!.url!,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) => progress == null ? child : placeholder,
                errorBuilder: (_, _, _) => placeholder,
              );

    return GestureDetector(
      onTap: attachment?.url == null && pending == null
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => _PhotoViewer(url: attachment?.url, bytes: pending?.bytes),
              )),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(width: 240, height: 240, child: image),
      ),
    );
  }

  Widget _document(BuildContext context, MessageAttachment? attachment, PendingAttachment? pending) {
    final theme = Theme.of(context);
    final foreground = mine ? Colors.white : AppColors.ink;
    final name = attachment?.fileName ?? pending?.fileName ?? 'Document.pdf';
    final size = attachment?.sizeBytes ?? pending!.bytes.length;
    final url = attachment?.url;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: url == null ? null : () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: mine ? Colors.white.withValues(alpha: 0.16) : theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.picture_as_pdf_rounded, size: 32, color: mine ? Colors.white : AppColors.coral),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'PDF · ${formatFileSize(size)}',
                    style: theme.textTheme.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A photo full screen, with pinch to zoom.
class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer({this.url, this.bytes});

  final String? url;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: Center(
        child: InteractiveViewer(
          maxScale: 5,
          child: bytes != null ? Image.memory(bytes!) : Image.network(url!),
        ),
      ),
    );
  }
}

/// The picked file above the input, waiting to be sent.
class _AttachmentDraft extends StatelessWidget {
  const _AttachmentDraft({required this.attachment, required this.onRemove});

  final PendingAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 6, right: 4),
      padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 44,
              height: 44,
              child: attachment.isImage
                  ? Image.memory(attachment.bytes, fit: BoxFit.cover)
                  : const Icon(Icons.picture_as_pdf_rounded, color: AppColors.coral, size: 32),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attachment.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${attachmentLabel(attachment.contentType)} · ${formatFileSize(attachment.bytes.length)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(tooltip: 'Remove file', icon: const Icon(Icons.close_rounded), onPressed: onRemove),
        ],
      ),
    );
  }
}

class _DaySeparator extends StatelessWidget {
  const _DaySeparator({required this.day});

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

OutlineInputBorder _pillBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: color, width: width));

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.hint,
    this.editing = false,
    this.banner,
    this.attachment,
    this.onAttach,
    this.hasAttachment = false,
  });

  final String hint;

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  /// Saving an edit instead of sending a new message.
  final bool editing;

  /// Shown above the input while replying or editing.
  final Widget? banner;

  /// The picked file, shown above the input.
  final Widget? attachment;

  /// Opens the file picker; null while editing.
  final VoidCallback? onAttach;

  /// A file is picked, so the message can be sent without text.
  final bool hasAttachment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?banner,
          ?attachment,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (onAttach != null)
                IconButton(
                  tooltip: 'Attach a photo or PDF',
                  icon: const Icon(Icons.attach_file_rounded),
                  onPressed: onAttach,
                ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  // Only show the counter once the user is close to the limit.
                  buildCounter: (context, {required currentLength, required isFocused, required maxLength}) =>
                      currentLength < 1800 || maxLength == null
                          ? null
                          : Text('$currentLength/$maxLength', style: Theme.of(context).textTheme.labelSmall),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: hint,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    border: _pillBorder(Theme.of(context).colorScheme.outline),
                    enabledBorder: _pillBorder(Theme.of(context).colorScheme.outline),
                    focusedBorder: _pillBorder(Theme.of(context).colorScheme.primary, width: 2),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) {
                  final canSend = value.text.trim().isNotEmpty || (hasAttachment && !editing);

                  return IconButton.filled(
                    tooltip: editing ? 'Save' : 'Send',
                    onPressed: canSend ? onSend : null,
                    icon: Icon(editing ? Icons.check_rounded : Icons.send_rounded),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Replying to Nino: ..." or "Editing message" above the input, with a button to cancel.
class _ComposerBanner extends StatelessWidget {
  const _ComposerBanner({required this.icon, required this.title, required this.text, required this.onClose});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 6, right: 4),
      padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: const Border(left: BorderSide(color: AppColors.iris, width: 3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.irisDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.irisDeep)),
                Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          IconButton(tooltip: 'Cancel', icon: const Icon(Icons.close_rounded), onPressed: onClose),
        ],
      ),
    );
  }
}

class _JumpToLatest extends StatelessWidget {
  const _JumpToLatest({required this.unseen, required this.onPressed});

  final int unseen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = FloatingActionButton.small(
      heroTag: null,
      tooltip: unseen == 0 ? 'Jump to latest' : '$unseen new messages. Jump to latest',
      onPressed: onPressed,
      backgroundColor: Colors.white,
      foregroundColor: AppColors.iris,
      child: const Icon(Icons.keyboard_arrow_down_rounded),
    );

    if (unseen == 0) return button;

    return Badge(label: Text('$unseen'), backgroundColor: AppColors.coral, child: button);
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _EmptyGroup extends StatelessWidget {
  const _EmptyGroup({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_2_outlined, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Say hi to $name', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Everyone in the group will see your message.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bubbles on both sides, anchored to the bottom like the real list.
class _MessagesSkeleton extends StatelessWidget {
  const _MessagesSkeleton();

  static const _bubbles = [(false, 0.55, 40.0), (true, 0.4, 40.0), (true, 0.62, 58.0), (false, 0.35, 40.0), (false, 0.6, 58.0), (true, 0.45, 40.0)];

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        reverse: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        children: [
          for (final (mine, widthFactor, height) in _bubbles)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: widthFactor,
                  child: SkeletonBox(height: height, radius: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
