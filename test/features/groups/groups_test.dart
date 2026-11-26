import 'package:campus_mobile/features/chat/data/models.dart';
import 'package:campus_mobile/features/groups/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Conversation parses a group, which has no other user', () {
    final conversation = Conversation.fromJson({
      'id': 'g1',
      'type': 'Group',
      'name': 'Algorithms study',
      'description': 'Weekly problem sets',
      'memberCount': 5,
      'otherUser': null,
      'lastMessage': null,
      'unreadCount': 0,
      'createdAt': '2026-11-02T10:00:00+00:00',
    });

    expect(conversation.isGroup, isTrue);
    expect(conversation.otherUser, isNull);
    expect(conversation.title, 'Algorithms study');
    expect(conversation.memberCount, 5);
    expect(conversation.lastActivity, conversation.createdAt);
    expect(conversation.copyWith(unreadCount: 3).title, 'Algorithms study');
  });

  test('GroupDetail parses members and the owner role', () {
    final group = GroupDetail.fromJson({
      'id': 'g1',
      'name': 'Algorithms study',
      'description': null,
      'myRole': 'Owner',
      'createdAt': '2026-11-02T10:00:00+00:00',
      'members': [
        {
          'userId': 'u1',
          'displayName': 'Ana',
          'avatarUrl': null,
          'isDeactivated': false,
          'role': 'Owner',
          'joinedAt': '2026-11-02T10:00:00+00:00',
        },
        {
          'userId': 'u2',
          'displayName': 'Nino',
          'avatarUrl': null,
          'isDeactivated': true,
          'role': 'Member',
          'joinedAt': '2026-11-02T10:05:00+00:00',
        },
      ],
    });

    expect(group.isOwner, isTrue);
    expect(group.members.first.isOwner, isTrue);
    expect(group.members.last.isOwner, isFalse);
    expect(group.members.last.isDeactivated, isTrue);
    expect(group.memberNames, {'u1': 'Ana', 'u2': 'Nino'});
  });
}
