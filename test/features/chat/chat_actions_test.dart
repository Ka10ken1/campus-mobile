import 'package:campus_mobile/core/network/api_client.dart';
import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/core/auth/token_storage.dart';
import 'package:campus_mobile/features/auth/session_controller.dart';
import 'package:campus_mobile/features/chat/chat_providers.dart';
import 'package:campus_mobile/features/chat/data/chat_repository.dart';
import 'package:campus_mobile/features/chat/screens/chat_screen.dart';
import 'package:campus_mobile/features/chat/data/models.dart';
import 'package:campus_mobile/shared/models/user.dart';
import 'package:flutter/material.dart';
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

ChatMessage _message(
  String id,
  String body, {
  String senderId = 'u2',
  bool isDeleted = false,
  DateTime? editedAt,
  MessageReply? replyTo,
  List<MessageReaction> reactions = const [],
}) =>
    ChatMessage(
      id: id,
      conversationId: 'c1',
      senderId: senderId,
      body: body,
      createdAt: DateTime(2026, 11, 18, 10),
      isDeleted: isDeleted,
      editedAt: editedAt,
      replyTo: replyTo,
      reactions: reactions,
    );

/// Serves [messages] and records what the chat screen asks the API to do with them.
class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository(this.messages) : super(ApiClient(TokenStorage()));

  final List<ChatMessage> messages;
  final calls = <String>[];

  ChatMessage _find(String id) => messages.firstWhere((m) => m.id == id);

  @override
  Future<List<Conversation>> getConversations() async => [];

  @override
  Future<Conversation> getConversation(String id) async => Conversation(
        id: id,
        unreadCount: 0,
        createdAt: DateTime(2026, 1, 1),
        otherUser: const ChatUser(id: 'u2', displayName: 'Nino', isDeactivated: false),
      );

  @override
  Future<MessagesPage> getMessages(String conversationId, {String? before}) async =>
      MessagesPage(items: messages, hasMore: false);

  @override
  Future<void> markRead(String conversationId) async {}

  @override
  Future<ChatMessage> sendMessage(String conversationId, String body, {String? replyToMessageId, String? attachmentFileId}) async {
    calls.add('send $body reply:$replyToMessageId');

    return _message('new', body, senderId: 'me', replyTo: replyToMessageId == null ? null : MessageReply.of(_find(replyToMessageId)));
  }

  @override
  Future<ChatMessage> editMessage(String conversationId, String messageId, String body) async {
    calls.add('edit $messageId $body');

    return _message(messageId, body, senderId: 'me', editedAt: DateTime(2026, 11, 18, 11));
  }

  @override
  Future<ChatMessage> deleteMessage(String conversationId, String messageId) async {
    calls.add('delete $messageId');

    return _message(messageId, '', senderId: 'me', isDeleted: true);
  }

  @override
  Future<ChatMessage> setReaction(String conversationId, String messageId, ReactionType reaction) async {
    calls.add('react $messageId ${reaction.apiValue}');

    final message = _find(messageId);

    return message.copyWith(reactions: [
      ...message.reactions.where((r) => r.userId != 'me'),
      MessageReaction(reaction: reaction, userId: 'me'),
    ]);
  }

  @override
  Future<ChatMessage> removeReaction(String conversationId, String messageId) async {
    calls.add('unreact $messageId');

    final message = _find(messageId);

    return message.copyWith(reactions: message.reactions.where((r) => r.userId != 'me').toList());
  }
}

final _visible = ValueNotifier(true);

Future<_FakeChatRepository> _open(WidgetTester tester, List<ChatMessage> messages) async {
  final repository = _FakeChatRepository(messages);
  _visible.value = true;

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        sessionProvider.overrideWith(_FakeSession.new),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ValueListenableBuilder<bool>(
          valueListenable: _visible,
          builder: (_, show, _) => show ? const ChatScreen(conversationId: 'c1') : const SizedBox(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return repository;
}

Future<void> _longPress(WidgetTester tester, String text) async {
  await tester.longPress(find.text(text));
  await tester.pumpAndSettle();
}

/// Closes the chat while the providers are still alive, as in the app, so its timers are cancelled.
Future<void> _leave(WidgetTester tester) async {
  _visible.value = false;
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('replying quotes the message and sends the reply to it', (tester) async {
    final repository = await _open(tester, [_message('m1', 'Who has the notes?')]);

    await _longPress(tester, 'Who has the notes?');
    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();

    expect(find.text('Replying to Nino'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'I do');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['send I do reply:m1']);
    expect(find.text('Replying to Nino'), findsNothing);
    // The quote inside the new bubble, plus the original message.
    expect(find.text('Who has the notes?'), findsNWidgets(2));

    await _leave(tester);
  });

  testWidgets('editing fills the input and saves the new text', (tester) async {
    final repository = await _open(tester, [_message('m1', 'See you at 5', senderId: 'me')]);

    await _longPress(tester, 'See you at 5');
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Editing message'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'See you at 5');

    await tester.enterText(find.byType(TextField), 'See you at 6');
    await tester.pump();
    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['edit m1 See you at 6']);
    expect(find.text('See you at 6'), findsOneWidget);
    expect(find.textContaining('edited'), findsOneWidget);

    await _leave(tester);
  });

  testWidgets('deleting asks first, then leaves a placeholder', (tester) async {
    final repository = await _open(tester, [_message('m1', 'Wrong chat', senderId: 'me')]);

    await _longPress(tester, 'Wrong chat');
    await tester.tap(find.text('Delete for everyone'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['delete m1']);
    expect(find.text('Wrong chat'), findsNothing);
    expect(find.text('You deleted this message'), findsOneWidget);

    await _leave(tester);
  });

  testWidgets('only my own messages can be edited or deleted', (tester) async {
    await _open(tester, [_message('m1', 'Hi from Nino')]);

    await _longPress(tester, 'Hi from Nino');

    expect(find.text('Reply'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete for everyone'), findsNothing);

    await _leave(tester);
  });

  testWidgets('reactions show as counted pills and tapping mine takes it back', (tester) async {
    final repository = await _open(tester, [
      _message('m1', 'Passed the exam!', reactions: const [
        MessageReaction(reaction: ReactionType.thanks, userId: 'u3'),
        MessageReaction(reaction: ReactionType.thanks, userId: 'me'),
      ]),
    ]);

    expect(find.bySemanticsLabel('Thanks, 2 people'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Thanks, 2 people'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['unreact m1']);
    expect(find.bySemanticsLabel('Thanks, 1 person'), findsOneWidget);

    await _leave(tester);
  });

  testWidgets('picking a reaction from the menu sets it', (tester) async {
    final repository = await _open(tester, [_message('m1', 'Passed the exam!')]);

    await _longPress(tester, 'Passed the exam!');
    await tester.tap(find.bySemanticsLabel('React with Love'));
    await tester.pumpAndSettle();

    expect(repository.calls, ['react m1 Love']);
    expect(find.bySemanticsLabel('Love, 1 person'), findsOneWidget);

    await _leave(tester);
  });

  testWidgets('a deleted message has no menu and replies to it say so', (tester) async {
    await _open(tester, [
      _message('m2', 'Ok', senderId: 'me', replyTo: const MessageReply(id: 'm1', senderId: 'u2', body: '', isDeleted: true)),
      _message('m1', '', isDeleted: true),
    ]);

    expect(find.text('This message was deleted'), findsOneWidget);
    expect(find.text('Deleted message'), findsOneWidget);

    await tester.longPress(find.text('This message was deleted'));
    await tester.pumpAndSettle();

    expect(find.text('Copy'), findsNothing);

    await _leave(tester);
  });

  test('ChatMessage reads replies, edits, deletion and reactions', () {
    final message = ChatMessage.fromJson({
      'id': 'm2',
      'conversationId': 'c1',
      'senderId': 'u2',
      'body': 'Same',
      'createdAt': '2026-11-18T10:00:00+00:00',
      'editedAt': '2026-11-18T10:05:00+00:00',
      'isDeleted': false,
      'replyTo': {'id': 'm1', 'senderId': 'me', 'body': 'Who is in?', 'isDeleted': false},
      'reactions': [
        {'reaction': 'Like', 'userId': 'me'},
        {'reaction': 'Laugh', 'userId': 'u3'},
        {'reaction': 'Like', 'userId': 'u4'},
        {'reaction': 'SomethingNew', 'userId': 'u5'},
      ],
    });

    expect(message.isEdited, isTrue);
    expect(message.replyTo!.body, 'Who is in?');
    expect(message.reactionOf('me'), ReactionType.like);
    expect(message.reactionOf('u9'), isNull);
    // A reaction this app version doesn't know is skipped.
    expect(message.reactionCounts, [(ReactionType.like, 2), (ReactionType.laugh, 1)]);
  });

  test('ChatMessage from an older API has no reply, edit or reactions', () {
    final message = ChatMessage.fromJson({
      'id': 'm1',
      'conversationId': 'c1',
      'senderId': 'u2',
      'body': 'Hi',
      'createdAt': '2026-11-18T10:00:00+00:00',
    });

    expect(message.isEdited, isFalse);
    expect(message.isDeleted, isFalse);
    expect(message.replyTo, isNull);
    expect(message.reactions, isEmpty);
  });

  testWidgets('a PDF shows its name and size, and a file without text has no empty caption', (tester) async {
    await _open(tester, [
      ChatMessage(
        id: 'm1',
        conversationId: 'c1',
        senderId: 'u2',
        body: '',
        createdAt: DateTime(2026, 11, 18, 10),
        attachment: const MessageAttachment(
          fileId: 'f1',
          contentType: 'application/pdf',
          fileName: 'lecture-3.pdf',
          sizeBytes: 2 * 1024 * 1024,
          url: 'https://download.test/f1',
        ),
      ),
    ]);

    expect(find.text('lecture-3.pdf'), findsOneWidget);
    expect(find.text('PDF · 2.0 MB'), findsOneWidget);
    // Only the time is under the file; no empty caption line.
    expect(find.descendant(of: find.byType(ListView), matching: find.text('')), findsNothing);

    await _leave(tester);
  });

  test('previews describe files sent without text', () {
    ChatMessage withFile(String body, String contentType) => ChatMessage(
          id: 'm1',
          conversationId: 'c1',
          senderId: 'u2',
          body: body,
          createdAt: DateTime(2026, 11, 18),
          attachment: MessageAttachment(fileId: 'f1', contentType: contentType, sizeBytes: 10),
        );

    expect(withFile('', 'image/jpeg').preview, 'Photo');
    expect(withFile('', 'application/pdf').preview, 'Document');
    expect(withFile('Board from today', 'image/png').preview, 'Board from today');
    expect(MessageReply.fromJson({'id': 'm1', 'senderId': 'u2', 'body': '', 'attachmentContentType': 'image/png'}).preview, 'Photo');
  });

  test('ChatMessage reads an attachment', () {
    final message = ChatMessage.fromJson({
      'id': 'm1',
      'conversationId': 'c1',
      'senderId': 'u2',
      'body': '',
      'createdAt': '2026-11-18T10:00:00+00:00',
      'attachment': {
        'fileId': 'f1',
        'contentType': 'image/webp',
        'fileName': 'board.webp',
        'sizeBytes': 1234,
        'url': 'https://download.test/f1',
      },
    });

    expect(message.attachment!.isImage, isTrue);
    expect(message.attachment!.url, 'https://download.test/f1');
    expect(message.preview, 'Photo');
  });
}
