import '../onboarding/models.dart';

class UserInfo {
  const UserInfo({
    required this.id,
    required this.displayName,
    required this.emailVerified,
    required this.isStudent,
    this.email,
    this.avatarUrl,
    this.currentEnrollment,
  });

  final String id;
  final String displayName;
  final String? email;
  final bool emailVerified;
  final String? avatarUrl;
  final bool isStudent;
  final Enrollment? currentEnrollment;

  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        email: json['email'] as String?,
        emailVerified: json['emailVerified'] as bool,
        avatarUrl: json['avatarUrl'] as String?,
        isStudent: json['isStudent'] as bool,
        currentEnrollment: json['currentEnrollment'] == null
            ? null
            : Enrollment.fromJson(json['currentEnrollment'] as Map<String, dynamic>),
      );
}
