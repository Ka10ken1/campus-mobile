enum DegreeLevel {
  bachelor('Bachelor', 'Bachelor'),
  master('Master', 'Master'),
  phd('PhD', 'PhD');

  const DegreeLevel(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static DegreeLevel fromApi(String value) => values.firstWhere((level) => level.apiValue == value);
}

class FieldOfStudy {
  const FieldOfStudy({required this.id, required this.name});

  final String id;
  final String name;

  factory FieldOfStudy.fromJson(Map<String, dynamic> json) => FieldOfStudy(
        id: json['id'] as String,
        name: json['name'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  // Compared by id so a refetched list still matches the dropdown's current selection.
  @override
  bool operator ==(Object other) => other is FieldOfStudy && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class University {
  const University({required this.id, required this.name});

  final String id;
  final String name;

  factory University.fromJson(Map<String, dynamic> json) => University(
        id: json['id'] as String,
        name: json['name'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  // Compared by id so a filter matches the same university from another list.
  @override
  bool operator ==(Object other) => other is University && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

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

class Enrollment {
  const Enrollment({
    required this.id,
    required this.university,
    required this.fieldOfStudy,
    required this.degreeLevel,
    required this.startYear,
    this.expectedGraduationYear,
    this.endedAt,
  });

  final String id;
  final University university;
  final FieldOfStudy fieldOfStudy;
  final DegreeLevel degreeLevel;
  final int startYear;
  final int? expectedGraduationYear;
  final DateTime? endedAt;

  factory Enrollment.fromJson(Map<String, dynamic> json) => Enrollment(
        id: json['id'] as String,
        university: University.fromJson(json['university'] as Map<String, dynamic>),
        fieldOfStudy: FieldOfStudy.fromJson(json['fieldOfStudy'] as Map<String, dynamic>),
        degreeLevel: DegreeLevel.fromApi(json['degreeLevel'] as String),
        startYear: json['startYear'] as int,
        expectedGraduationYear: json['expectedGraduationYear'] as int?,
        endedAt: json['endedAt'] == null ? null : DateTime.parse(json['endedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'university': university.toJson(),
        'fieldOfStudy': fieldOfStudy.toJson(),
        'degreeLevel': degreeLevel.apiValue,
        'startYear': startYear,
        'expectedGraduationYear': expectedGraduationYear,
        'endedAt': endedAt?.toIso8601String(),
      };
}
