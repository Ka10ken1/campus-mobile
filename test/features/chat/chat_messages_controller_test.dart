import 'dart:async';

import 'package:campus_mobile/core/auth/token_storage.dart';
import 'package:campus_mobile/core/files/files_repository.dart';
import 'package:campus_mobile/core/network/api_client.dart';
import 'package:campus_mobile/core/network/api_exception.dart';
import 'package:campus_mobile/features/auth/session_controller.dart';
import 'package:campus_mobile/features/chat/chat_messages_controller.dart';
import 'package:campus_mobile/features/chat/chat_providers.dart';
import 'package:campus_mobile/features/chat/data/chat_realtime.dart';
import 'package:campus_mobile/features/chat/data/chat_repository.dart';
import 'package:campus_mobile/features/chat/data/models.dart';
import 'package:campus_mobile/shared/models/user.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = UserInfo(
  id: 'me',
  displayName: 'Me',
  emailVerified: true,
  isStudent: true,
  interests: [],
  privacy: PrivacySettings(profileVisibility: Audience.everyone, messagePermission: Audience.everyone),
);

class _FakeSession extends SessionController {
  @override
  Future<UserInfo?> build() async => _me;
}

/// Lets a test push hub events.
class _FakeRealtime extends ChatRealtime {
  _FakeRealtime() : super(ApiClient(TokenStorage()));

  final incoming = StreamController<ChatMessage>.broadcast();

  @override
  Stream<ChatMessage> get messages => incoming.stream;

  @override
  Stream<ChatMessage> get messageUpdates => const Stream.empty();

  @override
  Stream<ConversationRead> get reads => const Stream.empty();

  @override
  Stream<void> get resynced => const Stream.empty();

  @override
  Stream<String> get groupChanged => const Stream.empty();
}

class _FakeRepository extends ChatRepository {
  _FakeRepository(this.page) : super(ApiClient(TokenStorage()));

  final List<ChatMessage> page;
  final sends = <Completer<ChatMessage>>[];
  Object? reactionError;

  @override
  Future<List<Conversation>> getConversations() async => [];

  @override
  Future<MessagesPage> getMessages(String conversationId, {String? before}) async =>
      MessagesPage(items: page, hasMore: false);

  @override
  Future<void> markRead(String conversationId) async {}

  @override
  Future<ChatMessage> sendMessage(String conversationId, String body, {String? replyToMessageId, String? attachmentFileId}) {
    final completer = Completer<ChatMessage>();

    sends.add(completer);

    return completer.future;
  }

  @override
  Future<ChatMessage> setReaction(String conversationId, String messageId, ReactionType reaction) async =>
      throw reactionError ?? StateError('unexpected');
}

/// Uploads finish when the test says so.
class _FakeFiles extends FilesRepository {
  _FakeFiles() : super(Dio(), Dio());

  final upload_ = Completer<String>();

  @override
  Future<String> upload({required Uint8List bytes, required String contentType, String? fileName, ValueChanged<double>? onProgress}) =>
      upload_.future;
}

ChatMessage _message(String id, String senderId, String body) =>
    ChatMessage(id: id, conversationId: 'c1', senderId: senderId, body: body, createdAt: DateTime.now());

Future<(ProviderContainer, _FakeRepository, _FakeRealtime)> _open({
  List<ChatMessage> page = const [],
  FilesRepository? files,
}) async {
  final repository = _FakeRepository(page);
  final realtime = _FakeRealtime();
  final container = ProviderContainer(
    overrides: [
      chatRepositoryProvider.overrideWithValue(repository),
      chatRealtimeProvider.overrideWithValue(realtime),
      sessionProvider.overrideWith(_FakeSession.new),
      if (files != null) filesRepositoryProvider.overrideWithValue(files),
    ],
  );

  addTearDown(container.dispose);
  await container.read(sessionProvider.future);
  // Keeps the auto-disposed provider alive, like the open chat screen does.
  container.listen(chatMessagesProvider('c1'), (_, _) {});
  await pumpEventQueue();

  return (container, repository, realtime);
}

void main() {
  test('the hub echoing my own message replaces the "sending" copy instead of doubling it', () async {
    final (container, repository, realtime) = await _open();
    final controller = container.read(chatMessagesProvider('c1').notifier);

    unawaited(controller.send('hello'));
    expect(container.read(chatMessagesProvider('c1')).messages.single.status, MessageStatus.sending);

    realtime.incoming.add(_message('server-1', 'me', 'hello'));
    await pumpEventQueue();

    final messages = container.read(chatMessagesProvider('c1')).messages;
    expect(messages, hasLength(1));
    expect(messages.single.id, 'server-1');

    repository.sends.single.complete(_message('server-1', 'me', 'hello'));
    await pumpEventQueue();
    expect(container.read(chatMessagesProvider('c1')).messages, hasLength(1));
  });

  test('messages from others count as unseen while scrolled away, and reset on return', () async {
    final (container, _, realtime) = await _open();
    final controller = container.read(chatMessagesProvider('c1').notifier);

    controller.setAwayFromLatest(true);
    realtime.incoming
      ..add(_message('m1', 'u2', 'hi'))
      ..add(_message('m2', 'u2', 'there'));
    await pumpEventQueue();

    expect(container.read(chatMessagesProvider('c1')).unseenNew, 2);

    controller.setAwayFromLatest(false);
    expect(container.read(chatMessagesProvider('c1')).unseenNew, 0);
  });

  test('a failed send marks the message failed and rethrows', () async {
    final (container, repository, _) = await _open();
    final controller = container.read(chatMessagesProvider('c1').notifier);

    final sending = controller.send('hello');
    repository.sends.single.completeError(ApiException(message: 'Offline'));

    await expectLater(sending, throwsA(isA<ApiException>()));
    expect(container.read(chatMessagesProvider('c1')).messages.single.status, MessageStatus.failed);
  });

  test('a reaction shows at once and is undone if the server refuses it', () async {
    final original = _message('m1', 'u2', 'hi');
    final (container, repository, _) = await _open(page: [original]);
    final controller = container.read(chatMessagesProvider('c1').notifier);

    repository.reactionError = ApiException(message: 'Nope');
    final reacting = controller.toggleReaction(original, ReactionType.values.first);

    expect(container.read(chatMessagesProvider('c1')).messages.single.reactionOf('me'), ReactionType.values.first);

    await expectLater(reacting, throwsA(isA<ApiException>()));
    expect(container.read(chatMessagesProvider('c1')).messages.single.reactionOf('me'), isNull);
  });

  test('leaving the chat while a photo uploads still sends the message', () async {
    final files = _FakeFiles();
    final repository = _FakeRepository(const []);
    final realtime = _FakeRealtime();
    final container = ProviderContainer(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        chatRealtimeProvider.overrideWithValue(realtime),
        sessionProvider.overrideWith(_FakeSession.new),
        filesRepositoryProvider.overrideWithValue(files),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);

    final open = container.listen(chatMessagesProvider('c1'), (_, _) {});
    await pumpEventQueue();

    final sending = container.read(chatMessagesProvider('c1').notifier).send(
          '',
          attachment: PendingAttachment(bytes: Uint8List(10), contentType: 'image/jpeg', fileName: 'board.jpg'),
        );

    // The user leaves the chat; the open screen was what kept its messages alive.
    open.close();
    await pumpEventQueue();

    files.upload_.complete('f1');
    await pumpEventQueue();

    expect(repository.sends, hasLength(1));
    repository.sends.single.complete(_message('server-1', 'me', ''));
    await sending;
  });
}
