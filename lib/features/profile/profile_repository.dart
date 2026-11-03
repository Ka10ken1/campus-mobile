import '../../core/api_client.dart';
import 'user_info.dart';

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
    String? avatarUrl,
    required List<String> interests,
    required List<String> canTeach,
    required List<String> wantsToLearn,
  }) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/users/me/profile', data: {
      'displayName': displayName,
      'bio': bio,
      'avatarUrl': avatarUrl,
      'interests': interests,
      'canTeach': canTeach,
      'wantsToLearn': wantsToLearn,
    });

    return UserInfo.fromJson(response.data!);
  }

  Future<PrivacySettings> updatePrivacy(PrivacySettings settings) async {
    final response = await _client.dio.put<Map<String, dynamic>>('/users/me/privacy', data: settings.toJson());

    return PrivacySettings.fromJson(response.data!);
  }

  Future<void> deactivateAccount() => _client.dio.post<void>('/users/me/deactivate');

  Future<void> deleteAccount() => _client.dio.delete<void>('/users/me');
}
