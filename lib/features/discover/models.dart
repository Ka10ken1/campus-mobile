import '../connections/models.dart';
import '../onboarding/models.dart';

class PagedResult<T> {
  const PagedResult({required this.items, required this.page, required this.hasMore});

  final List<T> items;
  final int page;
  final bool hasMore;

  factory PagedResult.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) fromItem) => PagedResult(
        items: (json['items'] as List<dynamic>).map((e) => fromItem(e as Map<String, dynamic>)).toList(),
        page: json['page'] as int,
        hasMore: json['hasMore'] as bool,
      );
}

/// A university as listed by GET /universities, used to filter discovery.
class UniversityOption {
  const UniversityOption({required this.id, required this.name, required this.city, required this.country});

  final String id;
  final String name;
  final String city;
  final String country;

  factory UniversityOption.fromJson(Map<String, dynamic> json) => UniversityOption(
        id: json['id'] as String,
        name: json['name'] as String,
        city: json['city'] as String,
        country: json['country'] as String,
      );

  @override
  bool operator ==(Object other) => other is UniversityOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class DiscoverFilters {
  const DiscoverFilters({this.search = '', this.university, this.fieldOfStudy, this.degreeLevel, this.interest});

  final String search;
  final University? university;
  final FieldOfStudy? fieldOfStudy;
  final DegreeLevel? degreeLevel;
  final String? interest;

  int get activeCount =>
      [university, fieldOfStudy, degreeLevel, interest].where((filter) => filter != null).length;

  /// Nullable filters are passed as functions so they can be cleared, e.g. `university: () => null`.
  DiscoverFilters copyWith({
    String? search,
    University? Function()? university,
    FieldOfStudy? Function()? fieldOfStudy,
    DegreeLevel? Function()? degreeLevel,
    String? Function()? interest,
  }) =>
      DiscoverFilters(
        search: search ?? this.search,
        university: university == null ? this.university : university(),
        fieldOfStudy: fieldOfStudy == null ? this.fieldOfStudy : fieldOfStudy(),
        degreeLevel: degreeLevel == null ? this.degreeLevel : degreeLevel(),
        interest: interest == null ? this.interest : interest(),
      );

  Map<String, dynamic> toQuery() => {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'universityId': ?university?.id,
        'fieldOfStudyId': ?fieldOfStudy?.id,
        'degreeLevel': ?degreeLevel?.apiValue,
        'interest': ?interest,
      };
}

/// Why a student was suggested, as a code plus a value the app words itself.
class MatchReason {
  const MatchReason({required this.code, this.value});

  final String code;
  final String? value;

  factory MatchReason.fromJson(Map<String, dynamic> json) => MatchReason(
        code: json['code'] as String,
        value: json['value'] as String?,
      );
}

class StudentSummary {
  const StudentSummary({
    required this.id,
    required this.displayName,
    required this.university,
    required this.fieldOfStudy,
    required this.degreeLevel,
    required this.sharedInterests,
    this.matchScore = 0,
    this.matchReasons = const [],
    this.avatarUrl,
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final University university;
  final FieldOfStudy fieldOfStudy;
  final DegreeLevel degreeLevel;
  final List<String> sharedInterests;
  final int matchScore;
  final List<MatchReason> matchReasons;

  factory StudentSummary.fromJson(Map<String, dynamic> json) => StudentSummary(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        university: University.fromJson(json['university'] as Map<String, dynamic>),
        fieldOfStudy: FieldOfStudy.fromJson(json['fieldOfStudy'] as Map<String, dynamic>),
        degreeLevel: DegreeLevel.fromApi(json['degreeLevel'] as String),
        sharedInterests: (json['sharedInterests'] as List<dynamic>).cast<String>(),
        matchScore: json['matchScore'] as int? ?? 0,
        matchReasons: (json['matchReasons'] as List<dynamic>? ?? const [])
            .map((e) => MatchReason.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Another student's public profile from GET /users/{id}.
class StudentProfile {
  const StudentProfile({
    required this.id,
    required this.displayName,
    required this.interests,
    required this.isStudent,
    this.canTeach = const [],
    this.wantsToLearn = const [],
    required this.isBlocked,
    required this.canMessage,
    this.connection,
    this.avatarUrl,
    this.bio,
    this.currentEnrollment,
  });

  final String id;
  final String displayName;
  final String? avatarUrl;
  final String? bio;
  final List<String> interests;
  final List<String> canTeach;
  final List<String> wantsToLearn;
  final bool isStudent;
  final Enrollment? currentEnrollment;

  /// I blocked them.
  final bool isBlocked;
  final bool canMessage;
  final ProfileConnection? connection;

  factory StudentProfile.fromJson(Map<String, dynamic> json) => StudentProfile(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        bio: json['bio'] as String?,
        interests: (json['interests'] as List<dynamic>).cast<String>(),
        canTeach: (json['canTeach'] as List<dynamic>? ?? const []).cast<String>(),
        wantsToLearn: (json['wantsToLearn'] as List<dynamic>? ?? const []).cast<String>(),
        isStudent: json['isStudent'] as bool,
        currentEnrollment: json['currentEnrollment'] == null
            ? null
            : Enrollment.fromJson(json['currentEnrollment'] as Map<String, dynamic>),
        isBlocked: json['isBlocked'] as bool? ?? false,
        canMessage: json['canMessage'] as bool,
        connection: json['connection'] == null
            ? null
            : ProfileConnection.fromJson(json['connection'] as Map<String, dynamic>),
      );
}
