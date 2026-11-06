class ChatUser {
  const ChatUser({required this.id, required this.displayName, required this.isDeactivated, this.avatarUrl});

  final String id;
  final String displayName;
  final String? avatarUrl;
  final bool isDeactivated;

  factory ChatUser.fromJson(Map<String, dynamic> json) => ChatUser(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        isDeactivated: json['isDeactivated'] as bool,
      );
}

/// Where a message is in being sent. Only messages I wrote on this device are ever not [sent].
enum MessageStatus { sent, sending, failed }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.status = MessageStatus.sent,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final MessageStatus status;

  ChatMessage copyWith({MessageStatus? status}) => ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        body: body,
        createdAt: createdAt,
        status: status ?? this.status,
      );

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        conversationId: json['conversationId'] as String,
        senderId: json['senderId'] as String,
        body: json['body'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.unreadCount,
    required this.createdAt,
    this.isGroup = false,
    this.name,
    this.description,
    this.memberCount = 2,
    this.otherUser,
    this.lastMessage,
  });

  final String id;
  final bool isGroup;
  final String? name;
  final String? description;
  final int memberCount;

  /// Only set for direct chats.
  final ChatUser? otherUser;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final DateTime createdAt;

  String get title => isGroup ? (name ?? 'Group') : (otherUser?.displayName ?? '');

  DateTime get lastActivity => lastMessage?.createdAt ?? createdAt;

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: json['id'] as String,
        isGroup: json['type'] == 'Group',
        name: json['name'] as String?,
        description: json['description'] as String?,
        memberCount: json['memberCount'] as int? ?? 2,
        otherUser: json['otherUser'] == null ? null : ChatUser.fromJson(json['otherUser'] as Map<String, dynamic>),
        lastMessage: json['lastMessage'] == null
            ? null
            : ChatMessage.fromJson(json['lastMessage'] as Map<String, dynamic>),
        unreadCount: json['unreadCount'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );

  Conversation copyWith({ChatMessage? lastMessage, int? unreadCount}) => Conversation(
        id: id,
        isGroup: isGroup,
        name: name,
        description: description,
        memberCount: memberCount,
        otherUser: otherUser,
        lastMessage: lastMessage ?? this.lastMessage,
        unreadCount: unreadCount ?? this.unreadCount,
        createdAt: createdAt,
      );
}

class MessagesPage {
  const MessagesPage({required this.items, required this.hasMore});

  /// Newest first.
  final List<ChatMessage> items;
  final bool hasMore;

  factory MessagesPage.fromJson(Map<String, dynamic> json) => MessagesPage(
        items: (json['items'] as List<dynamic>).map((e) => ChatMessage.fromJson(e as Map<String, dynamic>)).toList(),
        hasMore: json['hasMore'] as bool,
      );
}

class ConversationRead {
  const ConversationRead({required this.conversationId, required this.userId, required this.readAt});

  final String conversationId;
  final String userId;
  final DateTime readAt;

  factory ConversationRead.fromJson(Map<String, dynamic> json) => ConversationRead(
        conversationId: json['conversationId'] as String,
        userId: json['userId'] as String,
        readAt: DateTime.parse(json['readAt'] as String).toLocal(),
      );
}

class BlockedUser {
  const BlockedUser({required this.id, required this.displayName, this.avatarUrl});

  final String id;
  final String displayName;
  final String? avatarUrl;

  factory BlockedUser.fromJson(Map<String, dynamic> json) => BlockedUser(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
      );
}
