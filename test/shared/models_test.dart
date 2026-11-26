import 'package:campus_mobile/core/network/api_exception.dart';
import 'package:campus_mobile/features/discover/data/models.dart';
import 'package:campus_mobile/shared/models/enrollment.dart';
import 'package:campus_mobile/shared/models/user.dart';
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

  test('UserInfo survives a round trip through toJson, as the session cache stores it', () {
    final original = UserInfo.fromJson({
      'id': '1',
      'displayName': 'Ana',
      'email': 'ana@example.com',
      'emailVerified': true,
      'avatarUrl': 'https://cdn.example.com/a.jpg',
      'bio': 'Hi',
      'interests': ['Chess'],
      'canTeach': ['Python'],
      'wantsToLearn': ['Go'],
      'privacy': {'profileVisibility': 'SameUniversity', 'messagePermission': 'Nobody'},
      'isStudent': true,
      'currentEnrollment': {
        'id': 'e1',
        'university': {'id': 'u1', 'name': 'Tbilisi State University'},
        'fieldOfStudy': {'id': 'f1', 'name': 'Computer Science'},
        'degreeLevel': 'Master',
        'startYear': 2024,
        'expectedGraduationYear': 2026,
        'endedAt': null,
      },
    });

    final copy = UserInfo.fromJson(original.toJson());

    expect(copy.toJson(), original.toJson());
    expect(copy.privacy.profileVisibility, Audience.sameUniversity);
    expect(copy.currentEnrollment!.university, original.currentEnrollment!.university);
    expect(copy.currentEnrollment!.degreeLevel, DegreeLevel.master);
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
    expect(user.interests, isEmpty);
    expect(user.privacy.profileVisibility, Audience.everyone);
  });

  test('UserInfo parses bio, interests and privacy settings', () {
    final user = UserInfo.fromJson({
      'id': '1',
      'displayName': 'Ana',
      'emailVerified': true,
      'isStudent': true,
      'bio': 'Hi!',
      'interests': ['Chess', 'Hiking'],
      'privacy': {'profileVisibility': 'SameUniversity', 'messagePermission': 'Nobody'},
    });

    expect(user.bio, 'Hi!');
    expect(user.interests, ['Chess', 'Hiking']);
    expect(user.privacy.profileVisibility, Audience.sameUniversity);
    expect(user.privacy.messagePermission, Audience.nobody);
    expect(user.privacy.toJson(), {'profileVisibility': 'SameUniversity', 'messagePermission': 'Nobody'});
  });

  test('Discovery page parses students and their shared interests', () {
    final page = PagedResult.fromJson({
      'items': [
        {
          'id': 'u2',
          'displayName': 'Nino',
          'avatarUrl': null,
          'university': {'id': 'u1', 'name': 'Tbilisi State University'},
          'fieldOfStudy': {'id': 'f1', 'name': 'Computer Science'},
          'degreeLevel': 'Master',
          'sharedInterests': ['Chess'],
        },
      ],
      'page': 1,
      'pageSize': 20,
      'hasMore': true,
    }, StudentSummary.fromJson);

    expect(page.hasMore, isTrue);
    expect(page.items.single.degreeLevel, DegreeLevel.master);
    expect(page.items.single.sharedInterests, ['Chess']);
  });

  test('Discovery page parses the match score and reasons, and tolerates their absence', () {
    Map<String, dynamic> student(Map<String, dynamic> extra) => {
          'id': 'u2',
          'displayName': 'Nino',
          'avatarUrl': null,
          'university': {'id': 'u1', 'name': 'Tbilisi State University'},
          'fieldOfStudy': {'id': 'f1', 'name': 'Computer Science'},
          'degreeLevel': 'Master',
          'sharedInterests': <String>[],
          ...extra,
        };

    final withReasons = StudentSummary.fromJson(student({
      'matchScore': 70,
      'matchReasons': [
        {'code': 'SameFieldOfStudy', 'value': 'Computer Science'},
        {'code': 'SameUniversity', 'value': null},
      ],
    }));

    expect(withReasons.matchScore, 70);
    expect(withReasons.matchReasons.map((r) => r.code), ['SameFieldOfStudy', 'SameUniversity']);
    expect(withReasons.matchReasons.first.value, 'Computer Science');

    final withoutReasons = StudentSummary.fromJson(student({}));

    expect(withoutReasons.matchScore, 0);
    expect(withoutReasons.matchReasons, isEmpty);
  });

  test('User info and student profiles parse the skills they can teach and want to learn', () {
    final profile = StudentProfile.fromJson({
      'id': 'u2',
      'displayName': 'Nino',
      'interests': <String>[],
      'canTeach': ['Python'],
      'wantsToLearn': ['Statistics', 'Guitar'],
      'isStudent': true,
      'canMessage': true,
    });

    expect(profile.canTeach, ['Python']);
    expect(profile.wantsToLearn, ['Statistics', 'Guitar']);

    final withoutSkills = StudentProfile.fromJson({
      'id': 'u3',
      'displayName': 'Gio',
      'interests': <String>[],
      'isStudent': true,
      'canMessage': true,
    });

    expect(withoutSkills.canTeach, isEmpty);
    expect(withoutSkills.wantsToLearn, isEmpty);
  });

  test('DiscoverFilters only sends the filters that are set', () {
    const filters = DiscoverFilters(
      search: '  ana ',
      fieldOfStudy: FieldOfStudy(id: 'f1', name: 'Computer Science'),
      degreeLevel: DegreeLevel.phd,
    );

    expect(filters.toQuery(), {'search': 'ana', 'fieldOfStudyId': 'f1', 'degreeLevel': 'PhD'});
    expect(filters.activeCount, 2);
    expect(const DiscoverFilters().toQuery(), isEmpty);
  });

  test('DiscoverFilters.copyWith can set and clear filters', () {
    const tsu = University(id: 'u1', name: 'TSU');
    final withUniversity = const DiscoverFilters(degreeLevel: DegreeLevel.master).copyWith(university: () => tsu);

    expect(withUniversity.university, const University(id: 'u1', name: 'Another name, same id'));
    expect(withUniversity.degreeLevel, DegreeLevel.master);
    expect(withUniversity.copyWith(university: () => null).university, isNull);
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
