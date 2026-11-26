import '../../../core/network/api_client.dart';
import 'models.dart';

class ConnectionsRepository {
  ConnectionsRepository(this._client);

  final ApiClient _client;

  Future<List<ConnectionRequest>> getIncomingRequests() => _getRequests('Incoming');

  Future<List<ConnectionRequest>> getSentRequests() => _getRequests('Outgoing');

  Future<List<ConnectionRequest>> _getRequests(String direction) async {
    final response = await _client.dio.get<List<dynamic>>(
      '/connection-requests',
      queryParameters: {'direction': direction, 'status': 'Pending'},
    );

    return response.data!.map((e) => ConnectionRequest.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<Connection>> getConnections() async {
    final response = await _client.dio.get<List<dynamic>>('/connections');

    return response.data!.map((e) => Connection.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> sendRequest(String userId) => _client.dio.post<void>('/users/$userId/connection-requests');

  Future<void> accept(String requestId) => _client.dio.post<void>('/connection-requests/$requestId/accept');

  Future<void> decline(String requestId) => _client.dio.post<void>('/connection-requests/$requestId/decline');

  Future<void> restore(String requestId) => _client.dio.post<void>('/connection-requests/$requestId/restore');

  Future<void> cancel(String requestId) => _client.dio.delete<void>('/connection-requests/$requestId');

  Future<void> removeConnection(String userId) => _client.dio.delete<void>('/connections/$userId');
}
