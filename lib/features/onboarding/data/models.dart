class UniversityEmail {
  const UniversityEmail({
    required this.id,
    required this.email,
    required this.universityName,
    required this.isVerified,
  });

  final String id;
  final String email;
  final String universityName;
  final bool isVerified;

  factory UniversityEmail.fromJson(Map<String, dynamic> json) => UniversityEmail(
        id: json['id'] as String,
        email: json['email'] as String,
        universityName: json['universityName'] as String,
        isVerified: json['isVerified'] as bool,
      );

  // Compared by id so a refetched list still matches the dropdown's current selection.
  @override
  bool operator ==(Object other) => other is UniversityEmail && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
