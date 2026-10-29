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

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;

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
    required this.otherUser,
    required this.unreadCount,
    required this.createdAt,
    this.lastMessage,
  });

  final String id;
  final ChatUser otherUser;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final DateTime createdAt;

  DateTime get lastActivity => lastMessage?.createdAt ?? createdAt;

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        id: json['id'] as String,
        otherUser: ChatUser.fromJson(json['otherUser'] as Map<String, dynamic>),
        lastMessage: json['lastMessage'] == null
            ? null
            : ChatMessage.fromJson(json['lastMessage'] as Map<String, dynamic>),
        unreadCount: json['unreadCount'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );

  Conversation copyWith({ChatMessage? lastMessage, int? unreadCount}) => Conversation(
        id: id,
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
