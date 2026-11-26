import '../../../core/network/api_client.dart';
import 'models.dart';

class GroupsRepository {
  GroupsRepository(this._client);

  final ApiClient _client;

  Future<GroupDetail> create({required String name, String? description, required List<String> memberIds}) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/groups',
      data: {'name': name, 'description': description, 'memberIds': memberIds},
    );

    return GroupDetail.fromJson(response.data!);
  }

  Future<GroupDetail> get(String id) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/groups/$id');

    return GroupDetail.fromJson(response.data!);
  }

  Future<void> update(String id, {required String name, String? description}) =>
      _client.dio.put<void>('/groups/$id', data: {'name': name, 'description': description});

  Future<GroupDetail> setPhoto(String id, String fileId) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/groups/$id/photo', data: {'fileId': fileId});

    return GroupDetail.fromJson(response.data!);
  }

  Future<GroupDetail> removePhoto(String id) async {
    final response = await _client.dio.delete<Map<String, dynamic>>('/groups/$id/photo');

    return GroupDetail.fromJson(response.data!);
  }

  Future<void> delete(String id) => _client.dio.delete<void>('/groups/$id');

  Future<void> addMembers(String id, List<String> userIds) =>
      _client.dio.post<void>('/groups/$id/members', data: {'userIds': userIds});

  Future<void> removeMember(String id, String userId) => _client.dio.delete<void>('/groups/$id/members/$userId');
}
