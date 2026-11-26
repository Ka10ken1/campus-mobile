import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/session_controller.dart';
import 'data/chat_realtime.dart';
import 'data/chat_repository.dart';
import 'data/models.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) => ChatRepository(ref.watch(apiClientProvider)));

final chatRealtimeProvider = Provider<ChatRealtime>((ref) {
  final realtime = ChatRealtime(ref.watch(apiClientProvider));

  ref.onDispose(realtime.disconnect);

  return realtime;
});

/// The conversation currently open on screen, so its incoming messages don't count as unread.
final openConversationProvider = NotifierProvider<OpenConversation, String?>(OpenConversation.new);

class OpenConversation extends Notifier<String?> {
  @override
  String? build() => null;

  void open(String conversationId) => state = conversationId;

  void close(String conversationId) {
    if (state == conversationId) state = null;
  }
}

/// Fires when someone adds me to a group while the app is open.
final addedToGroupProvider = Provider<StreamController<Conversation>>((ref) {
  final controller = StreamController<Conversation>.broadcast();

  ref.onDispose(controller.close);

  return controller;
});

final conversationsProvider = AsyncNotifierProvider<ConversationsController, List<Conversation>>(
  ConversationsController.new,
);

final unreadChatsProvider = Provider<int>(
  (ref) => ref.watch(conversationsProvider).value?.where((x) => x.unreadCount > 0).length ?? 0,
);

/// The newest page of each chat opened this session, so reopening one shows it at once while it refreshes.
/// Starts empty for every signed-in user.
final chatMessageCacheProvider = Provider<Map<String, List<ChatMessage>>>((ref) {
  ref.watch(sessionProvider.select((session) => session.value?.id));

  return {};
});

/// One conversation with its details; reloads when the group changes.
final conversationProvider = FutureProvider.autoDispose.family<Conversation, String>((ref, id) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.groupChanged.where((changed) => changed == id)]);

  return ref.watch(chatRepositoryProvider).getConversation(id);
});

final blockedUsersProvider = FutureProvider.autoDispose<List<BlockedUser>>(
  (ref) => ref.watch(chatRepositoryProvider).getBlockedUsers(),
);

/// My chats, newest activity first, kept current by the chat hub's events.
class ConversationsController extends AsyncNotifier<List<Conversation>> {
  @override
  Future<List<Conversation>> build() async {
    // Starts over for a different signed-in user.
    final userId = ref.watch(sessionProvider.select((session) => session.value?.id));

    if (userId == null) return [];

    final realtime = ref.watch(chatRealtimeProvider);
    final subscriptions = [
      realtime.messages.listen((message) => _onMessage(message, userId)),
      realtime.messageUpdates.listen(_onMessageUpdated),
      realtime.reads.listen((read) => _onRead(read, userId)),
      realtime.groupChanged.listen((_) => _onGroupChanged()),
      realtime.resynced.listen((_) => refresh()),
    ];

    ref.onDispose(() {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    });

    return ref.read(chatRepositoryProvider).getConversations();
  }

  Future<void> refresh() async {
    final conversations = await AsyncValue.guard(() => ref.read(chatRepositoryProvider).getConversations());

    // Keep showing the old list if a background refresh fails.
    if (conversations.hasValue || !state.hasValue) state = conversations;
  }

  Future<void> _onGroupChanged() async {
    final before = state.value?.map((x) => x.id).toSet();

    await refresh();

    if (before == null) return;

    for (final conversation in state.value ?? <Conversation>[]) {
      if (conversation.isGroup && !before.contains(conversation.id)) {
        ref.read(addedToGroupProvider).add(conversation);
      }
    }
  }

  /// Clears the unread badge locally right away; the read endpoint is called by the chat screen.
  void markReadLocally(String conversationId) => _update(conversationId, (x) => x.copyWith(unreadCount: 0));

  void _onMessage(ChatMessage message, String userId) {
    final conversations = state.value;

    if (conversations == null) return;

    if (!conversations.any((x) => x.id == message.conversationId)) {
      // A new chat, or one that had no messages yet.
      unawaited(refresh());
      return;
    }

    final isUnread = message.senderId != userId && ref.read(openConversationProvider) != message.conversationId;

    _update(
      message.conversationId,
      (x) => x.copyWith(lastMessage: message, unreadCount: isUnread ? x.unreadCount + 1 : null),
    );
  }

  /// Keeps the chat list preview in step when the last message is edited or deleted.
  void _onMessageUpdated(ChatMessage message) {
    final conversation = state.value?.where((x) => x.id == message.conversationId).firstOrNull;

    if (conversation?.lastMessage?.id != message.id) return;

    _update(message.conversationId, (x) => x.copyWith(lastMessage: message));
  }

  void _onRead(ConversationRead read, String userId) {
    // Only my own reads (e.g. on another device) change my unread counts.
    if (read.userId == userId) markReadLocally(read.conversationId);
  }

  void _update(String conversationId, Conversation Function(Conversation) change) {
    final conversations = state.value;

    if (conversations == null) return;

    final updated = [
      for (final conversation in conversations) conversation.id == conversationId ? change(conversation) : conversation,
    ]..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));

    state = AsyncData(updated);
  }
}
