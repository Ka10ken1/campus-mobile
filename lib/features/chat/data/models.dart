import 'dart:typed_data';

import '../../../core/files/file_types.dart';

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

/// The reactions the API accepts, in the order they're offered.
enum ReactionType {
  like(1, 'Like'),
  love(2, 'Love'),
  laugh(3, 'Laugh'),
  wow(4, 'Wow'),
  sad(5, 'Sad'),
  thanks(6, 'Thanks');

  const ReactionType(this.id, this.apiValue);

  final int id;
  final String apiValue;

  static ReactionType? tryParse(String? value) => values.where((x) => x.apiValue == value).firstOrNull;
}

/// "Photo" or "Document", for previews of a message that has no text of its own.
String attachmentLabel(String contentType) => contentType == pdfContentType ? 'Document' : 'Photo';

/// A file sent with a message.
class MessageAttachment {
  const MessageAttachment({
    required this.fileId,
    required this.contentType,
    required this.sizeBytes,
    this.fileName,
    this.url,
  });

  final String fileId;
  final String contentType;
  final String? fileName;
  final int sizeBytes;

  /// A short-lived signed link; only set where the file can be shown.
  final String? url;

  bool get isImage => imageContentTypes.contains(contentType);

  factory MessageAttachment.fromJson(Map<String, dynamic> json) => MessageAttachment(
        fileId: json['fileId'] as String,
        contentType: json['contentType'] as String,
        fileName: json['fileName'] as String?,
        sizeBytes: json['sizeBytes'] as int,
        url: json['url'] as String?,
      );
}

/// A file picked on this device for a message that hasn't been sent yet.
class PendingAttachment {
  const PendingAttachment({required this.bytes, required this.contentType, required this.fileName, this.uploadedFileId});

  final Uint8List bytes;
  final String contentType;
  final String fileName;

  /// Set once the upload finished, so trying again only re-sends the message.
  final String? uploadedFileId;

  bool get isImage => imageContentTypes.contains(contentType);

  PendingAttachment uploaded(String fileId) =>
      PendingAttachment(bytes: bytes, contentType: contentType, fileName: fileName, uploadedFileId: fileId);
}

/// A short preview of the message a reply answers.
class MessageReply {
  const MessageReply({
    required this.id,
    required this.senderId,
    required this.body,
    this.isDeleted = false,
    this.attachmentContentType,
  });

  final String id;
  final String senderId;
  final String body;
  final bool isDeleted;
  final String? attachmentContentType;

  /// The text to show for the quoted message.
  String get preview => body.isEmpty && attachmentContentType != null ? attachmentLabel(attachmentContentType!) : body;

  factory MessageReply.of(ChatMessage message) => MessageReply(
        id: message.id,
        senderId: message.senderId,
        body: message.body,
        isDeleted: message.isDeleted,
        attachmentContentType: message.attachment?.contentType ?? message.pendingAttachment?.contentType,
      );

  factory MessageReply.fromJson(Map<String, dynamic> json) => MessageReply(
        id: json['id'] as String,
        senderId: json['senderId'] as String,
        body: json['body'] as String,
        isDeleted: json['isDeleted'] as bool? ?? false,
        attachmentContentType: json['attachmentContentType'] as String?,
      );
}

class MessageReaction {
  const MessageReaction({required this.reaction, required this.userId});

  final ReactionType reaction;
  final String userId;

  /// Null for a reaction this version of the app doesn't know.
  static MessageReaction? tryParse(Map<String, dynamic> json) {
    final reaction = ReactionType.tryParse(json['reaction'] as String?);

    return reaction == null ? null : MessageReaction(reaction: reaction, userId: json['userId'] as String);
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    required this.createdAt,
    this.status = MessageStatus.sent,
    this.editedAt,
    this.isDeleted = false,
    this.replyTo,
    this.reactions = const [],
    this.attachment,
    this.pendingAttachment,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
  final DateTime createdAt;
  final MessageStatus status;
  final DateTime? editedAt;
  final bool isDeleted;
  final MessageReply? replyTo;
  final MessageAttachment? attachment;

  /// The file being uploaded with a message I'm still sending from this device.
  final PendingAttachment? pendingAttachment;

  /// One entry per person who reacted, oldest first.
  final List<MessageReaction> reactions;

  bool get isEdited => editedAt != null;

  /// What the chat list and quotes show: the text, or "Photo" / "Document" for a file sent without text.
  String get preview {
    final contentType = attachment?.contentType ?? pendingAttachment?.contentType;

    return body.isEmpty && contentType != null ? attachmentLabel(contentType) : body;
  }

  /// The reaction [userId] chose, if any.
  ReactionType? reactionOf(String? userId) => reactions.where((x) => x.userId == userId).firstOrNull?.reaction;

  /// Each reaction used, with how many people chose it, in the order they were first used.
  List<(ReactionType reaction, int count)> get reactionCounts {
    final counts = <ReactionType, int>{};

    for (final reaction in reactions) {
      counts[reaction.reaction] = (counts[reaction.reaction] ?? 0) + 1;
    }

    return [for (final entry in counts.entries) (entry.key, entry.value)];
  }

  ChatMessage copyWith({
    MessageStatus? status,
    MessageReply? replyTo,
    List<MessageReaction>? reactions,
    PendingAttachment? pendingAttachment,
  }) =>
      ChatMessage(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        body: body,
        createdAt: createdAt,
        status: status ?? this.status,
        editedAt: editedAt,
        isDeleted: isDeleted,
        replyTo: replyTo ?? this.replyTo,
        reactions: reactions ?? this.reactions,
        attachment: attachment,
        pendingAttachment: pendingAttachment ?? this.pendingAttachment,
      );

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: json['id'] as String,
        conversationId: json['conversationId'] as String,
        senderId: json['senderId'] as String,
        body: json['body'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        editedAt: json['editedAt'] == null ? null : DateTime.parse(json['editedAt'] as String).toLocal(),
        isDeleted: json['isDeleted'] as bool? ?? false,
        replyTo: json['replyTo'] == null ? null : MessageReply.fromJson(json['replyTo'] as Map<String, dynamic>),
        reactions: (json['reactions'] as List<dynamic>? ?? [])
            .map((e) => MessageReaction.tryParse(e as Map<String, dynamic>))
            .nonNulls
            .toList(),
        attachment: json['attachment'] == null
            ? null
            : MessageAttachment.fromJson(json['attachment'] as Map<String, dynamic>),
      );
}

/// Combines two lists of messages, dropping duplicates (the sender also receives their own message
/// from the hub) and keeping newest first.
List<ChatMessage> mergeMessages(List<ChatMessage> a, List<ChatMessage> b) {
  final byId = {for (final message in [...b, ...a]) message.id: message};

  // Messages still being sent, or that failed, stay at the newest end however their clock compares.
  int rank(ChatMessage message) => message.status == MessageStatus.sent ? 0 : 1;

  return byId.values.toList()
    ..sort((x, y) {
      final byRank = rank(y).compareTo(rank(x));

      return byRank != 0 ? byRank : y.createdAt.compareTo(x.createdAt);
    });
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
    this.photoUrl,
  });

  final String id;
  final bool isGroup;
  final String? name;
  final String? description;
  final int memberCount;

  /// The group's photo; direct chats show the other person's avatar instead.
  final String? photoUrl;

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
        photoUrl: json['photoUrl'] as String?,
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
        photoUrl: photoUrl,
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
