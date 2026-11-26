import 'package:campus_mobile/features/chat/widgets/icebreaker.dart';
import 'package:campus_mobile/features/chat/data/models.dart';
import 'package:campus_mobile/core/utils/time_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Conversation parses the other user, last message and unread count', () {
    final conversation = Conversation.fromJson({
      'id': 'c1',
      'otherUser': {'id': 'u2', 'displayName': 'Nino', 'avatarUrl': null, 'isDeactivated': false},
      'lastMessage': {
        'id': 'm1',
        'conversationId': 'c1',
        'senderId': 'u2',
        'body': 'Hi!',
        'createdAt': '2026-10-29T10:00:00+00:00',
      },
      'unreadCount': 2,
      'createdAt': '2026-10-28T10:00:00+00:00',
    });

    expect(conversation.otherUser!.displayName, 'Nino');
    expect(conversation.isGroup, isFalse);
    expect(conversation.title, 'Nino');
    expect(conversation.lastMessage!.body, 'Hi!');
    expect(conversation.unreadCount, 2);
    expect(conversation.lastActivity, conversation.lastMessage!.createdAt);
    expect(conversation.copyWith(unreadCount: 0).unreadCount, 0);
  });

  test('Starter messages lead with what the students share, and always offer a plain hi', () {
    expect(
      starterMessages(
        displayName: 'Nino Kapanadze',
        sharedInterests: ['Chess'],
        sharedField: 'Computer Science',
        sharedUniversity: 'TSU',
      ),
      [
        'Hey! I saw you\'re into Chess too 😄',
        'Hi! How are you finding Computer Science so far?',
        'Hey Nino! Fellow TSU student here 👋',
      ],
    );
    expect(starterMessages(displayName: 'Nino'), ['Hi Nino! 👋']);
  });

  test('Chat list times show the clock today, then Yesterday, then the date', () {
    final now = DateTime(2026, 10, 29, 18);

    expect(formatChatListTime(DateTime(2026, 10, 29, 9, 5), now: now), '09:05');
    expect(formatChatListTime(DateTime(2026, 10, 28, 23, 59), now: now), 'Yesterday');
    expect(formatChatListTime(DateTime(2026, 10, 3, 12), now: now), '03/10');
    expect(formatDay(DateTime(2026, 9, 1), now: now), '01/09/2026');
  });
}
