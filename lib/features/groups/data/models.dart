class GroupMember {
  const GroupMember({
    required this.userId,
    required this.displayName,
    required this.isDeactivated,
    required this.isOwner,
    required this.joinedAt,
    this.avatarUrl,
  });

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final bool isDeactivated;
  final bool isOwner;
  final DateTime joinedAt;

  factory GroupMember.fromJson(Map<String, dynamic> json) => GroupMember(
        userId: json['userId'] as String,
        displayName: json['displayName'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        isDeactivated: json['isDeactivated'] as bool,
        isOwner: json['role'] == 'Owner',
        joinedAt: DateTime.parse(json['joinedAt'] as String).toLocal(),
      );
}

class GroupDetail {
  const GroupDetail({
    required this.id,
    required this.name,
    required this.isOwner,
    required this.members,
    required this.createdAt,
    this.description,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String? description;
  final String? photoUrl;

  /// I own it.
  final bool isOwner;
  final List<GroupMember> members;
  final DateTime createdAt;

  Map<String, String> get memberNames => {for (final member in members) member.userId: member.displayName};

  factory GroupDetail.fromJson(Map<String, dynamic> json) => GroupDetail(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        photoUrl: json['photoUrl'] as String?,
        isOwner: json['myRole'] == 'Owner',
        members: (json['members'] as List<dynamic>).map((e) => GroupMember.fromJson(e as Map<String, dynamic>)).toList(),
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}
