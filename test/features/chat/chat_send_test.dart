import 'dart:async';

import 'package:campus_mobile/core/network/api_client.dart';
import 'package:campus_mobile/core/network/api_exception.dart';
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

/// A chat repository whose sends are controlled by the test.
class _FakeChatRepository extends ChatRepository {
  _FakeChatRepository() : super(ApiClient(TokenStorage()));

  final sends = <Completer<ChatMessage>>[];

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
      const MessagesPage(items: [], hasMore: false);

  @override
  Future<void> markRead(String conversationId) async {}

  @override
  Future<ChatMessage> sendMessage(String conversationId, String body, {String? replyToMessageId, String? attachmentFileId}) {
    final completer = Completer<ChatMessage>();

    sends.add(completer);

    return completer.future;
  }
}

ChatMessage _delivered(String body) => ChatMessage(
      id: 'server-$body',
      conversationId: 'c1',
      senderId: 'me',
      body: body,
      createdAt: DateTime.now(),
    );

Future<(_FakeChatRepository, ValueNotifier<bool>)> _open(WidgetTester tester) async {
  final repository = _FakeChatRepository();
  final visible = ValueNotifier(true);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        sessionProvider.overrideWith(_FakeSession.new),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: ValueListenableBuilder<bool>(
          valueListenable: visible,
          builder: (_, show, _) => show ? const ChatScreen(conversationId: 'c1') : const SizedBox(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return (repository, visible);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send'));
  await tester.pump();
}

/// Closes the chat while the providers are still alive, as in the app, so its timers are cancelled.
Future<void> _close(WidgetTester tester, ValueNotifier<bool> visible) async {
  visible.value = false;
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('a sent message appears at once as sending, then as delivered', (tester) async {
    final (repository, visible) = await _open(tester);

    await _type(tester, 'hello');

    // Shown immediately, input cleared, still waiting on the server.
    expect(find.text('hello'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);

    repository.sends.single.complete(_delivered('hello'));
    await tester.pumpAndSettle();

    expect(find.text('hello'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsNothing);
    expect(find.text('Not sent · Tap to retry'), findsNothing);

    await _close(tester, visible);
  });

  testWidgets('a failed message says so and can be retried', (tester) async {
    final (repository, visible) = await _open(tester);

    await _type(tester, 'hello');
    repository.sends.single.completeError(ApiException(message: 'Offline'));
    await tester.pumpAndSettle();

    expect(find.text('hello'), findsOneWidget);
    expect(find.text('Not sent · Tap to retry'), findsOneWidget);

    await tester.tap(find.text('hello'));
    await tester.pump();

    expect(repository.sends, hasLength(2));
    expect(find.text('Not sent · Tap to retry'), findsNothing);
    expect(find.byIcon(Icons.schedule), findsOneWidget);

    repository.sends.last.complete(_delivered('hello'));
    await tester.pumpAndSettle();

    expect(find.text('hello'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsNothing);

    await _close(tester, visible);
  });
}
