import 'package:campus_mobile/core/api_exception.dart';
import 'package:campus_mobile/features/onboarding/models.dart';
import 'package:campus_mobile/features/profile/user_info.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('UserInfo parses a student with a current enrollment', () {
    final user = UserInfo.fromJson({
      'id': '1',
      'displayName': 'Ana',
      'email': 'ana@example.com',
      'emailVerified': true,
      'avatarUrl': null,
      'isStudent': true,
      'currentEnrollment': {
        'id': 'e1',
        'university': {'id': 'u1', 'name': 'Tbilisi State University'},
        'fieldOfStudy': {'id': 'f1', 'name': 'Computer Science'},
        'degreeLevel': 'PhD',
        'startYear': 2024,
        'expectedGraduationYear': null,
        'endedAt': null,
      },
    });

    expect(user.isStudent, isTrue);
    expect(user.currentEnrollment!.degreeLevel, DegreeLevel.phd);
    expect(user.currentEnrollment!.expectedGraduationYear, isNull);
  });

  test('UserInfo parses a user who has not enrolled yet', () {
    final user = UserInfo.fromJson({
      'id': '1',
      'displayName': 'Ana',
      'emailVerified': false,
      'isStudent': false,
    });

    expect(user.isStudent, isFalse);
    expect(user.currentEnrollment, isNull);
  });

  test('ApiException reads the API problem details', () {
    final request = RequestOptions(path: '/enrollments');
    final error = DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: 409,
        data: {'title': 'Conflict', 'detail': 'Already enrolled.', 'errorCode': 'Conflict'},
      ),
    );

    final exception = ApiException.from(error);

    expect(exception.message, 'Already enrolled.');
    expect(exception.errorCode, 'Conflict');
    expect(exception.statusCode, 409);
  });

  test('ApiException explains unreachable servers', () {
    final error = DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError);

    expect(ApiException.from(error).message, contains("Can't reach the server"));
  });
}
