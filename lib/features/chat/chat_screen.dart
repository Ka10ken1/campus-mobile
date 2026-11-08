import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../auth/session_controller.dart';
import '../calendar/sessions_banner.dart';
import '../groups/groups_providers.dart';
import '../groups/models.dart';
import 'chat_providers.dart';
import 'connection_banner.dart';
import 'icebreaker.dart';
import 'models.dart';
import 'report_sheet.dart';
import 'time_format.dart';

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
  Timer? _markReadDebounce;

  // Newest first, matching the reversed list.
  var _messages = <ChatMessage>[];
  var _hasMore = true;
  var _loading = false;
  var _loadedOnce = false;
  var _olderFailed = false;
  var _nextLocalId = 0;
  String? _error;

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
      ..add(realtime.reads.listen(_onRead))
      ..add(realtime.resynced.listen((_) => _loadNewest()));

    _scroll.addListener(_onScroll);
    _loadNewest();
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _markReadDebounce?.cancel();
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
        _messages = _merge(page.items, _messages);
        // Only trust hasMore on first load; afterwards older pages are already loaded or loading.
        if (_messages.length == page.items.length) _hasMore = page.hasMore;
        _loadedOnce = true;
        _error = null;
      });

      _markRead();
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _loadOlder() async {
    if (_loading || !_hasMore || !_messages.any((m) => m.status == MessageStatus.sent)) return;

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
          : _messages.where((m) => !(m.status == MessageStatus.sending && m.body == message.body)).toList();

      _messages = _merge([message], remaining);
      if (fromOther && _awayFromLatest) _unseenNew++;
    });

    // While scrolled up the user hasn't seen it yet; it's marked read when they return to the bottom.
    if (fromOther && !_awayFromLatest) _markRead();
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
    final body = failed?.body ?? _input.text.trim();
    final myId = ref.read(sessionProvider).value?.id;

    if (body.isEmpty || myId == null) return;

    final local = failed?.copyWith(status: MessageStatus.sending) ??
        ChatMessage(
          id: 'local-${_nextLocalId++}',
          conversationId: widget.conversationId,
          senderId: myId,
          body: body,
          createdAt: DateTime.now(),
          status: MessageStatus.sending,
        );

    if (failed == null) _input.clear();

    setState(() => _messages = _merge([local], _messages));
    if (_scroll.hasClients) _jumpToLatest();

    try {
      final sent = await ref.read(chatRepositoryProvider).sendMessage(widget.conversationId, body);

      if (!mounted) return;

      setState(() => _messages = _merge([sent], _messages.where((m) => m.id != local.id).toList()));
    } catch (e) {
      if (!mounted) return;

      setState(() => _messages = _merge([local.copyWith(status: MessageStatus.failed)], _messages));
      showInfoSnack(context, 'Message not sent. ${ApiException.from(e).message}');
    }
  }

  void _discard(ChatMessage message) {
    setState(() => _messages = _messages.where((m) => m.id != message.id).toList());
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: const Text('Copy'),
              onTap: () => Navigator.pop(context, 'copy'),
            ),
            if (message.senderId != ref.read(sessionProvider).value?.id)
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

    if (!mounted) return;

    switch (action) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: message.body));
        if (mounted) showInfoSnack(context, 'Message copied');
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
    final conversation = conversationAsync.value;
    final myId = ref.watch(sessionProvider).value?.id;
    final otherUser = conversation?.otherUser;
    final isGroup = conversation?.isGroup ?? false;
    final group = isGroup ? ref.watch(groupProvider(widget.conversationId)).value : null;
    // A group that answers 404 is one I was removed from or that was deleted.
    final removed = isGroup && conversationAsync.hasError && ApiException.from(conversationAsync.error!).statusCode == 404;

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
                        const GroupAvatar(size: 42),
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
                        onTap: otherUser.isDeactivated ? null : () => context.push('/discover/${otherUser.id}'),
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
                  Positioned.fill(child: _buildMessages(myId, conversation, group)),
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
                hint: isGroup ? 'Message the group' : 'Message',
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessages(String? myId, Conversation? conversation, GroupDetail? group) {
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
      if (!_loadedOnce || conversation == null) return const Center(child: CircularProgressIndicator());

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
                onRetry: message.status == MessageStatus.failed ? () => _send(message) : null,
                onLongPress: () => _showMessageActions(message),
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
    this.senderName,
    this.senderColor,
    this.leading,
    this.onRetry,
    this.onLongPress,
  });

  final ChatMessage message;
  final bool mine;
  final String? senderName;
  final Color? senderColor;

  /// Group chats put the sender's avatar (or a spacer) beside their messages.
  final Widget? leading;

  /// Set for a message that failed to send; tapping it tries again.
  final VoidCallback? onRetry;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = mine ? Colors.white : AppColors.ink;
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
            Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              child: Text(message.body, style: theme.textTheme.bodyLarge?.copyWith(color: foreground)),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (message.status == MessageStatus.sending) ...[
                  Icon(Icons.schedule, size: 12, color: foreground.withValues(alpha: 0.85)),
                  const SizedBox(width: 4),
                ],
                Text(
                  formatTime(message.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.85)),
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

    final tappable = Semantics(
      label: '$who at ${formatTime(message.createdAt)}: ${message.body}$status',
      excludeSemantics: true,
      onTap: onRetry,
      onLongPress: onLongPress,
      child: GestureDetector(onTap: onRetry, onLongPress: onLongPress, child: bubble),
    );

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
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [tappable, ?failedNotice]),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          tappable,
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
  });

  final String hint;

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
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
              final canSend = value.text.trim().isNotEmpty;

              return IconButton.filled(
                tooltip: 'Send',
                onPressed: canSend ? onSend : null,
                icon: const Icon(Icons.send_rounded),
              );
            },
          ),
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
