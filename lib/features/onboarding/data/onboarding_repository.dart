import '../../../core/network/api_client.dart';
import '../../../shared/models/enrollment.dart';
import 'models.dart';

class OnboardingRepository {
  OnboardingRepository(this._client);

  final ApiClient _client;

  Future<List<UniversityEmail>> getUniversityEmails() async {
    final response = await _client.dio.get<List<dynamic>>('/university-emails');

    return response.data!.map((e) => UniversityEmail.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<UniversityEmail> addUniversityEmail(String email) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/university-emails', data: {'email': email});

    return UniversityEmail.fromJson(response.data!);
  }

  Future<UniversityEmail> verifyUniversityEmail({required String id, required String code}) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/university-emails/verify',
      data: {'universityEmailId': id, 'code': code},
    );

    return UniversityEmail.fromJson(response.data!);
  }

  Future<List<FieldOfStudy>> getFieldsOfStudy() async {
    final response = await _client.dio.get<List<dynamic>>('/fields-of-study');

    return response.data!.map((e) => FieldOfStudy.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Enrollment> createEnrollment({
    required String universityEmailId,
    required String fieldOfStudyId,
    required DegreeLevel degreeLevel,
    required int startYear,
    int? expectedGraduationYear,
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>('/enrollments', data: {
      'universityEmailId': universityEmailId,
      'fieldOfStudyId': fieldOfStudyId,
      'degreeLevel': degreeLevel.apiValue,
      'startYear': startYear,
      'expectedGraduationYear': expectedGraduationYear,
    });

    return Enrollment.fromJson(response.data!);
  }

  Future<void> endEnrollment(String id) => _client.dio.patch<void>('/enrollments/$id/end');
}
