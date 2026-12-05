import '../../../core/network/api_client.dart';
import '../../../shared/models/user.dart';

class ProfileRepository {
  ProfileRepository(this._client);

  final ApiClient _client;

  Future<UserInfo> getUserInfo() async {
    final response = await _client.dio.get<Map<String, dynamic>>('/userInfo');

    return UserInfo.fromJson(response.data!);
  }

  Future<UserInfo> updateProfile({
    required String displayName,
    String? bio,
    required List<String> interests,
    required List<String> canTeach,
    required List<String> wantsToLearn,
  }) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/users/me/profile', data: {
      'displayName': displayName,
      'bio': bio,
      'interests': interests,
      'canTeach': canTeach,
      'wantsToLearn': wantsToLearn,
    });

    return UserInfo.fromJson(response.data!);
  }

  Future<UserInfo> setAvatar(String fileId) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/users/me/avatar', data: {'fileId': fileId});

    return UserInfo.fromJson(response.data!);
  }

  Future<UserInfo> removeAvatar() async {
    final response = await _client.dio.delete<Map<String, dynamic>>('/users/me/avatar');

    return UserInfo.fromJson(response.data!);
  }

  Future<PrivacySettings> updatePrivacy(PrivacySettings settings) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/users/me/privacy', data: settings.toRequest());

    return PrivacySettings.fromJson(response.data!);
  }

  Future<void> deactivateAccount() => _client.dio.post<void>('/users/me/deactivate');

  Future<void> deleteAccount() => _client.dio.delete<void>('/users/me');
}
