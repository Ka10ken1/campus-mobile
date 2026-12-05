import '../../features/policies/data/models.dart';
import 'enrollment.dart';

/// Who may see a profile or send a message; the API's ProfileVisibility and MessagePermission share these values.
enum Audience {
  everyone(1, 'Everyone', 'Everyone'),
  sameUniversity(2, 'SameUniversity', 'My university'),
  nobody(3, 'Nobody', 'Nobody');

  const Audience(this.id, this.apiValue, this.label);

  final int id;
  final String apiValue;
  final String label;

  static Audience fromApi(String? value) =>
      values.firstWhere((audience) => audience.apiValue == value, orElse: () => everyone);
}

class PrivacySettings {
  const PrivacySettings({required this.profileVisibility, required this.messagePermission});

  final Audience profileVisibility;
  final Audience messagePermission;

  factory PrivacySettings.fromJson(Map<String, dynamic>? json) => PrivacySettings(
        profileVisibility: Audience.fromApi(json?['profileVisibility'] as String?),
        messagePermission: Audience.fromApi(json?['messagePermission'] as String?),
      );

  Map<String, dynamic> toJson() => {
        'profileVisibility': profileVisibility.apiValue,
        'messagePermission': messagePermission.apiValue,
      };

  Map<String, dynamic> toRequest() => {'profileVisibility': profileVisibility.id, 'messagePermission': messagePermission.id};
}

class UserInfo {
  const UserInfo({
    required this.id,
    required this.displayName,
    required this.emailVerified,
    required this.isStudent,
    required this.interests,
    required this.privacy,
    this.canTeach = const [],
    this.wantsToLearn = const [],
    this.email,
    this.avatarUrl,
    this.bio,
    this.currentEnrollment,
    this.pendingPolicies = const [],
  });

  final String id;
  final String displayName;
  final String? email;
  final bool emailVerified;
  final String? avatarUrl;
  final String? bio;
  final List<String> interests;
  final List<String> canTeach;
  final List<String> wantsToLearn;
  final PrivacySettings privacy;
  final bool isStudent;
  final Enrollment? currentEnrollment;

  /// Current policy versions the user hasn't accepted yet; the app asks for them before anything else.
  final List<Policy> pendingPolicies;

  factory UserInfo.fromJson(Map<String, dynamic> json) => UserInfo(
        id: json['id'] as String,
        displayName: json['displayName'] as String,
        email: json['email'] as String?,
        emailVerified: json['emailVerified'] as bool,
        avatarUrl: json['avatarUrl'] as String?,
        bio: json['bio'] as String?,
        interests: (json['interests'] as List<dynamic>? ?? []).cast<String>(),
        canTeach: (json['canTeach'] as List<dynamic>? ?? []).cast<String>(),
        wantsToLearn: (json['wantsToLearn'] as List<dynamic>? ?? []).cast<String>(),
        privacy: PrivacySettings.fromJson(json['privacy'] as Map<String, dynamic>?),
        isStudent: json['isStudent'] as bool,
        currentEnrollment: json['currentEnrollment'] == null
            ? null
            : Enrollment.fromJson(json['currentEnrollment'] as Map<String, dynamic>),
        pendingPolicies: (json['pendingPolicies'] as List<dynamic>? ?? [])
            .map((policy) => Policy.fromJson(policy as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'email': email,
        'emailVerified': emailVerified,
        'avatarUrl': avatarUrl,
        'bio': bio,
        'interests': interests,
        'canTeach': canTeach,
        'wantsToLearn': wantsToLearn,
        'privacy': privacy.toJson(),
        'isStudent': isStudent,
        'currentEnrollment': currentEnrollment?.toJson(),
        'pendingPolicies': pendingPolicies.map((policy) => policy.toJson()).toList(),
      };

  UserInfo withPrivacy(PrivacySettings privacy) => UserInfo(
        id: id,
        displayName: displayName,
        email: email,
        emailVerified: emailVerified,
        avatarUrl: avatarUrl,
        bio: bio,
        interests: interests,
        canTeach: canTeach,
        wantsToLearn: wantsToLearn,
        privacy: privacy,
        isStudent: isStudent,
        currentEnrollment: currentEnrollment,
        pendingPolicies: pendingPolicies,
      );
}
