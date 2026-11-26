import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/files/files_repository.dart';
import '../../core/network/api_exception.dart';
import '../auth/session_controller.dart';
import 'chat_providers.dart';
import 'data/chat_repository.dart';
import 'data/models.dart';

/// The messages of one open chat, kept current by the chat hub.
final chatMessagesProvider = NotifierProvider.autoDispose.family<ChatMessagesController, ChatMessagesState, String>(
  ChatMessagesController.new,
);

class ChatMessagesState {
  const ChatMessagesState({
    this.messages = const [],
    this.hasMore = true,
    this.loadedOnce = false,
    this.loadingOlder = false,
    this.olderFailed = false,
    this.error,
    this.otherReadAt,
    this.awayFromLatest = false,
    this.unseenNew = 0,
    this.uploadProgress = const {},
  });

  /// Newest first, matching the reversed list.
  final List<ChatMessage> messages;
  final bool hasMore;
  final bool loadedOnce;
  final bool loadingOlder;
  final bool olderFailed;

  /// Why the newest page couldn't be loaded; cleared by the next successful load.
  final String? error;

  /// When the other person last read this chat during this session (direct chats only).
  final DateTime? otherReadAt;

  /// Scrolled away from the newest message, and how many arrived from others since.
  final bool awayFromLatest;
  final int unseenNew;

  /// How much of each sending message's attachment has been uploaded, from 0 to 1, by message id.
  final Map<String, double> uploadProgress;

  ChatMessagesState copyWith({
    List<ChatMessage>? messages,
    bool? hasMore,
    bool? loadedOnce,
    bool? loadingOlder,
    bool? olderFailed,
    String? Function()? error,
    DateTime? otherReadAt,
    bool? awayFromLatest,
    int? unseenNew,
    Map<String, double>? uploadProgress,
  }) =>
      ChatMessagesState(
        messages: messages ?? this.messages,
        hasMore: hasMore ?? this.hasMore,
        loadedOnce: loadedOnce ?? this.loadedOnce,
        loadingOlder: loadingOlder ?? this.loadingOlder,
        olderFailed: olderFailed ?? this.olderFailed,
        error: error == null ? this.error : error(),
        otherReadAt: otherReadAt ?? this.otherReadAt,
        awayFromLatest: awayFromLatest ?? this.awayFromLatest,
        unseenNew: unseenNew ?? this.unseenNew,
        uploadProgress: uploadProgress ?? this.uploadProgress,
      );
}

/// Loads, pages and updates the messages of [conversationId], and sends new ones.
/// Failures the user should hear about are rethrown after the state reflects them, for the screen to explain.
class ChatMessagesController extends Notifier<ChatMessagesState> {
  ChatMessagesController(this.conversationId);

  final String conversationId;

  // Shown from the cache until the first page arrives, which then replaces it.
  var _fromCache = false;
  var _nextLocalId = 0;
  Timer? _markReadDebounce;

  // The latest state, still readable while the provider is being disposed.
  var _latest = const ChatMessagesState();

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  String? get _myId => ref.read(sessionProvider).value?.id;

  @override
  ChatMessagesState build() {
    final realtime = ref.read(chatRealtimeProvider);
    final subscriptions = [
      realtime.messages.listen(_onMessage),
      realtime.messageUpdates.listen(_onMessageUpdated),
      realtime.reads.listen(_onRead),
      realtime.resynced.listen((_) => loadNewest()),
    ];

    final cache = ref.read(chatMessageCacheProvider);

    listenSelf((_, next) => _latest = next);
    ref.onDispose(() {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
      _markReadDebounce?.cancel();
      cache[conversationId] =
          _latest.messages.where((m) => m.status == MessageStatus.sent).take(ChatRepository.pageSize).toList();
    });

    final cached = cache[conversationId];

    _fromCache = cached != null;
    // State can't change while it's being built.
    Future.microtask(loadNewest);

    return ChatMessagesState(messages: cached ?? const []);
  }

  Future<void> loadNewest() async {
    try {
      final page = await _repository.getMessages(conversationId);

      if (!ref.mounted) return;

      if (_fromCache) {
        // The cached copy may be stale, so the fresh page replaces it; only unsent local messages stay.
        state = state.copyWith(
          messages: mergeMessages(page.items, state.messages.where((m) => m.status != MessageStatus.sent).toList()),
          hasMore: page.hasMore,
          loadedOnce: true,
          error: () => null,
        );
        _fromCache = false;
      } else {
        final messages = mergeMessages(page.items, state.messages);

        state = state.copyWith(
          messages: messages,
          // Only trust hasMore on first load; afterwards older pages are already loaded or loading.
          hasMore: messages.length == page.items.length ? page.hasMore : null,
          loadedOnce: true,
          error: () => null,
        );
      }

      _markRead();
    } catch (e) {
      if (ref.mounted) state = state.copyWith(error: () => ApiException.from(e).message);
    }
  }

  /// Loads the page before the oldest message. Throws if it fails, after marking [ChatMessagesState.olderFailed].
  Future<void> loadOlder() async {
    final sent = state.messages.where((m) => m.status == MessageStatus.sent);

    if (state.loadingOlder || _fromCache || !state.hasMore || sent.isEmpty) return;

    state = state.copyWith(loadingOlder: true, olderFailed: false);

    try {
      final page = await _repository.getMessages(conversationId, before: sent.last.id);

      if (!ref.mounted) return;

      state = state.copyWith(messages: mergeMessages(state.messages, page.items), hasMore: page.hasMore);
    } catch (e) {
      if (ref.mounted) state = state.copyWith(olderFailed: true);
      rethrow;
    } finally {
      if (ref.mounted) state = state.copyWith(loadingOlder: false);
    }
  }

  /// Tells the controller whether the newest message is in view; messages that arrived while scrolled up
  /// count as read once the user is back at the bottom.
  void setAwayFromLatest(bool away) {
    if (away == state.awayFromLatest) return;

    state = state.copyWith(awayFromLatest: away, unseenNew: away ? null : 0);

    if (!away) _markRead();
  }

  /// Sends a new message. It shows up straight away as "sending" and turns into a tap-to-retry bubble
  /// if it can't be delivered, in which case the failure is rethrown.
  Future<void> send(String body, {PendingAttachment? attachment, MessageReply? replyTo}) async {
    final myId = _myId;

    if ((body.isEmpty && attachment == null) || myId == null) return;

    await _deliver(ChatMessage(
      id: 'local-${_nextLocalId++}',
      conversationId: conversationId,
      senderId: myId,
      body: body,
      createdAt: DateTime.now(),
      status: MessageStatus.sending,
      replyTo: replyTo,
      pendingAttachment: attachment,
    ));
  }

  /// Tries a failed message again; an attachment that already uploaded isn't sent twice.
  Future<void> retry(ChatMessage failed) => _deliver(failed.copyWith(status: MessageStatus.sending));

  Future<void> _deliver(ChatMessage local) async {
    // Read up front: if the user leaves the chat mid-upload this controller is disposed,
    // but the message should still go out.
    final repository = _repository;
    final files = ref.read(filesRepositoryProvider);

    state = state.copyWith(messages: mergeMessages([local], state.messages));

    try {
      var pending = local.pendingAttachment;

      if (pending != null && pending.uploadedFileId == null) {
        final id = local.id;

        _setUploadProgress(id, 0);

        final fileId = await files.upload(
          bytes: pending.bytes,
          contentType: pending.contentType,
          fileName: pending.fileName,
          onProgress: (fraction) {
            if (ref.mounted) _setUploadProgress(id, fraction);
          },
        );

        // Remembered so that trying again doesn't upload the file a second time.
        pending = pending.uploaded(fileId);
        local = local.copyWith(pendingAttachment: pending);
      }

      final sent = await repository.sendMessage(
        conversationId,
        local.body,
        replyToMessageId: local.replyTo?.id,
        attachmentFileId: pending?.uploadedFileId,
      );

      if (!ref.mounted) return;

      state = state.copyWith(
        messages: mergeMessages([sent], state.messages.where((m) => m.id != local.id).toList()),
        uploadProgress: _withoutProgress(local.id),
      );
    } catch (e) {
      // Nobody is left to tell once the chat is closed.
      if (!ref.mounted) return;

      state = state.copyWith(
        messages: mergeMessages([local.copyWith(status: MessageStatus.failed)], state.messages),
        uploadProgress: _withoutProgress(local.id),
      );
      rethrow;
    }
  }

  void _setUploadProgress(String messageId, double fraction) {
    state = state.copyWith(uploadProgress: {...state.uploadProgress, messageId: fraction});
  }

  Map<String, double> _withoutProgress(String messageId) => {...state.uploadProgress}..remove(messageId);

  /// Drops a message that was never delivered.
  void discard(ChatMessage message) {
    state = state.copyWith(messages: state.messages.where((m) => m.id != message.id).toList());
  }

  Future<void> edit(ChatMessage message, String body) async {
    final updated = await _repository.editMessage(conversationId, message.id, body);

    if (ref.mounted) _replace(updated);
  }

  Future<void> delete(ChatMessage message) async {
    final updated = await _repository.deleteMessage(conversationId, message.id);

    if (ref.mounted) _replace(updated);
  }

  /// Picks [reaction] as mine, or takes it back if it's already mine. Shown at once, undone (and rethrown) if it fails.
  Future<void> toggleReaction(ChatMessage message, ReactionType reaction) async {
    final myId = _myId;

    if (myId == null) return;

    final removing = message.reactionOf(myId) == reaction;

    _replace(message.copyWith(reactions: [
      ...message.reactions.where((r) => r.userId != myId),
      if (!removing) MessageReaction(reaction: reaction, userId: myId),
    ]));

    try {
      final updated = removing
          ? await _repository.removeReaction(conversationId, message.id)
          : await _repository.setReaction(conversationId, message.id, reaction);

      if (ref.mounted) _replace(updated);
    } catch (e) {
      if (!ref.mounted) return;

      _replace(message);
      rethrow;
    }
  }

  void _onRead(ConversationRead read) {
    if (read.conversationId != conversationId || read.userId == _myId) return;

    state = state.copyWith(otherReadAt: read.readAt);
  }

  void _onMessage(ChatMessage message) {
    if (message.conversationId != conversationId) return;

    final fromOther = message.senderId != _myId;

    // The hub can echo my own message before the send call returns; drop the local "sending" copy.
    final remaining = fromOther
        ? state.messages
        : state.messages
            .where((m) => !(m.status == MessageStatus.sending &&
                m.body == message.body &&
                m.pendingAttachment?.uploadedFileId == message.attachment?.fileId))
            .toList();

    state = state.copyWith(
      messages: mergeMessages([message], remaining),
      unseenNew: fromOther && state.awayFromLatest ? state.unseenNew + 1 : null,
    );

    // While scrolled up the user hasn't seen it yet; it's marked read when they return to the bottom.
    if (fromOther && !state.awayFromLatest) _markRead();
  }

  void _onMessageUpdated(ChatMessage message) {
    if (message.conversationId != conversationId) return;
    if (!state.messages.any((m) => m.id == message.id || m.replyTo?.id == message.id)) return;

    _replace(message);
  }

  /// Puts the server's latest copy of [updated] in the list, and refreshes the previews of replies to it.
  void _replace(ChatMessage updated) {
    state = state.copyWith(messages: [
      for (final m in state.messages)
        if (m.id == updated.id)
          updated
        else if (m.replyTo?.id == updated.id)
          m.copyWith(replyTo: MessageReply.of(updated))
        else
          m,
    ]);
  }

  void _markRead() {
    ref.read(conversationsProvider.notifier).markReadLocally(conversationId);

    // Bursts of incoming messages only need one read call.
    _markReadDebounce?.cancel();
    _markReadDebounce = Timer(const Duration(milliseconds: 500), () {
      _repository.markRead(conversationId).ignore();
    });
  }
}
