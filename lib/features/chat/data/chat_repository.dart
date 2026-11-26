import '../../../core/network/api_client.dart';
import 'models.dart';

class ChatRepository {
  ChatRepository(this._client);

  final ApiClient _client;

  static const pageSize = 50;

  Future<List<Conversation>> getConversations() async {
    final response = await _client.dio.get<List<dynamic>>('/conversations');

    return response.data!.map((e) => Conversation.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Conversation> getConversation(String id) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/conversations/$id');

    return Conversation.fromJson(response.data!);
  }

  /// Returns the existing chat with [userId], or starts one.
  Future<Conversation> startConversation(String userId) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/conversations', data: {'userId': userId});

    return Conversation.fromJson(response.data!);
  }

  Future<MessagesPage> getMessages(String conversationId, {String? before}) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/conversations/$conversationId/messages',
      queryParameters: {'before': ?before, 'limit': pageSize},
    );

    return MessagesPage.fromJson(response.data!);
  }

  Future<ChatMessage> sendMessage(
    String conversationId,
    String body, {
    String? replyToMessageId,
    String? attachmentFileId,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/conversations/$conversationId/messages',
      data: {'body': body, 'replyToMessageId': ?replyToMessageId, 'attachmentFileId': ?attachmentFileId},
    );

    return ChatMessage.fromJson(response.data!);
  }

  Future<ChatMessage> editMessage(String conversationId, String messageId, String body) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/conversations/$conversationId/messages/$messageId',
      data: {'body': body},
    );

    return ChatMessage.fromJson(response.data!);
  }

  /// Deletes the message for everyone; it stays in the chat as a "deleted" placeholder.
  Future<ChatMessage> deleteMessage(String conversationId, String messageId) async {
    final response = await _client.dio.delete<Map<String, dynamic>>('/conversations/$conversationId/messages/$messageId');

    return ChatMessage.fromJson(response.data!);
  }

  /// Sets my reaction, replacing any I had on this message.
  Future<ChatMessage> setReaction(String conversationId, String messageId, ReactionType reaction) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/conversations/$conversationId/messages/$messageId/reaction',
      data: {'reaction': reaction.apiValue},
    );

    return ChatMessage.fromJson(response.data!);
  }

  Future<ChatMessage> removeReaction(String conversationId, String messageId) async {
    final response = await _client.dio.delete<Map<String, dynamic>>(
      '/conversations/$conversationId/messages/$messageId/reaction',
    );

    return ChatMessage.fromJson(response.data!);
  }

  Future<void> markRead(String conversationId) => _client.dio.post<void>('/conversations/$conversationId/read');

  Future<List<BlockedUser>> getBlockedUsers() async {
    final response = await _client.dio.get<List<dynamic>>('/users/me/blocked');

    return response.data!.map((e) => BlockedUser.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> block(String userId) => _client.dio.post<void>('/users/$userId/block');

  Future<void> unblock(String userId) => _client.dio.delete<void>('/users/$userId/block');

  Future<void> report({String? userId, String? messageId, required String reason, String? details}) =>
      _client.dio.post<void>(
        '/reports',
        data: {'userId': ?userId, 'messageId': ?messageId, 'reason': reason, 'details': ?details},
      );
}
