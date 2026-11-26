import '../../../core/network/api_client.dart';
import 'models.dart';

class ServiceTierRepository {
  ServiceTierRepository(this._client);

  final ApiClient _client;

  Future<ServiceTierInfo> getCurrent() async {
    final response = await _client.dio.get<Map<String, dynamic>>('/users/info/service-tier');

    return ServiceTierInfo.fromJson(response.data!);
  }
}
