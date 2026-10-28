import '../../core/api_client.dart';
import 'user_info.dart';

class ProfileRepository {
  ProfileRepository(this._client);

  final ApiClient _client;

  Future<UserInfo> getUserInfo() async {
    final response = await _client.dio.get<Map<String, dynamic>>('/userInfo');

    return UserInfo.fromJson(response.data!);
  }
}
