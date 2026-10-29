import '../../core/api_client.dart';
import 'models.dart';

class DiscoverRepository {
  DiscoverRepository(this._client);

  final ApiClient _client;

  static const pageSize = 20;

  Future<PagedResult<StudentSummary>> discover(DiscoverFilters filters, {required int page}) async {
    final response = await _client.dio.get<Map<String, dynamic>>(
      '/users',
      queryParameters: {...filters.toQuery(), 'page': page, 'pageSize': pageSize},
    );

    return PagedResult.fromJson(response.data!, StudentSummary.fromJson);
  }

  Future<StudentProfile> getProfile(String id) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/users/$id');

    return StudentProfile.fromJson(response.data!);
  }

  Future<List<UniversityOption>> getUniversities() async {
    final response = await _client.dio.get<List<dynamic>>('/universities');

    return response.data!.map((e) => UniversityOption.fromJson(e as Map<String, dynamic>)).toList();
  }
}
