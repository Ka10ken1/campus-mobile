import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../groups/groups_providers.dart';
import '../groups/models.dart';
import 'chat_providers.dart';
import 'icebreaker.dart';
import 'models.dart';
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
  var _sending = false;
  var _loadedOnce = false;
  String? _error;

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
    if (_loading || !_hasMore || _messages.isEmpty) return;

    setState(() => _loading = true);

    try {
      final page = await ref
          .read(chatRepositoryProvider)
          .getMessages(widget.conversationId, before: _messages.last.id);

      if (!mounted) return;

      setState(() {
        _messages = _merge(_messages, page.items);
        _hasMore = page.hasMore;
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onMessage(ChatMessage message) {
    if (message.conversationId != widget.conversationId) return;

    final fromOther = message.senderId != ref.read(sessionProvider).value?.id;

    setState(() {
      _messages = _merge([message], _messages);
      if (fromOther && _awayFromLatest) _unseenNew++;
    });

    if (fromOther) _markRead();
  }

  void _markRead() {
    ref.read(conversationsProvider.notifier).markReadLocally(widget.conversationId);

    // Bursts of incoming messages only need one read call.
    _markReadDebounce?.cancel();
    _markReadDebounce = Timer(const Duration(milliseconds: 500), () {
      ref.read(chatRepositoryProvider).markRead(widget.conversationId).ignore();
    });
  }

  Future<void> _send() async {
    final body = _input.text.trim();

    if (body.isEmpty || _sending) return;

    setState(() => _sending = true);

    try {
      final message = await ref.read(chatRepositoryProvider).sendMessage(widget.conversationId, body);

      if (!mounted) return;

      _input.clear();
      setState(() => _messages = _merge([message], _messages));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Combines two lists of messages, dropping duplicates (the sender also receives their own message
  /// from the hub) and keeping newest first.
  static List<ChatMessage> _merge(List<ChatMessage> a, List<ChatMessage> b) {
    final byId = {for (final message in [...b, ...a]) message.id: message};

    return byId.values.toList()..sort((x, y) => y.createdAt.compareTo(x.createdAt));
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
                sending: _sending,
                onSend: _send,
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

    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      itemCount: _messages.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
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
                leading: group == null || mine
                    ? null
                    : startsGroup
                        ? UserAvatar(name: sender?.displayName ?? '?', url: sender?.avatarUrl, radius: 16)
                        : const SizedBox(width: 32),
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
  const _Bubble({required this.message, required this.mine, this.senderName, this.senderColor, this.leading});

  final ChatMessage message;
  final bool mine;
  final String? senderName;
  final Color? senderColor;

  /// Group chats put the sender's avatar (or a spacer) beside their messages.
  final Widget? leading;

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
            Text(
              formatTime(message.createdAt),
              style: theme.textTheme.labelSmall?.copyWith(color: foreground.withValues(alpha: 0.75)),
            ),
          ],
        ),
      ),
    );

    if (mine) return Align(alignment: Alignment.centerRight, child: bubble);

    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          bubble,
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
    required this.sending,
    required this.onSend,
    required this.hint,
  });

  final String hint;

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool sending;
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
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: hint,
                counterText: '',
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
              final canSend = !sending && value.text.trim().isNotEmpty;

              return IconButton.filled(
                tooltip: 'Send',
                onPressed: canSend ? onSend : null,
                icon: sending ? const ButtonSpinner() : const Icon(Icons.send_rounded),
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
      tooltip: 'Jump to latest',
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
