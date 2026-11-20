/// Feature names as the API's FeatureEnum sends them.
abstract final class Features {
  static const crossUniversityDiscovery = 'CrossUniversityDiscovery';
  static const dailyConnectionRequests = 'DailyConnectionRequests';
  static const uploadMaxSize = 'UploadMaxSize';
  static const activeStudyPlans = 'ActiveStudyPlans';
  static const monthlyAiHelperRequests = 'MonthlyAiHelperRequests';
}

/// What the user's service tier allows for one feature, and how much of it they've used.
class FeatureAllowance {
  const FeatureAllowance({
    required this.feature,
    required this.name,
    required this.kind,
    required this.period,
    required this.isEnabled,
    this.limit,
    this.used,
    this.resetsAt,
  });

  final String feature;
  final String name;
  final String kind;
  final String period;
  final bool isEnabled;

  /// Null means unlimited.
  final int? limit;
  final int? used;
  final DateTime? resetsAt;

  factory FeatureAllowance.fromJson(Map<String, dynamic> json) => FeatureAllowance(
        feature: json['feature'] as String,
        name: json['name'] as String,
        kind: json['kind'] as String,
        period: json['period'] as String,
        isEnabled: json['isEnabled'] as bool,
        limit: json['limit'] as int?,
        used: json['used'] as int?,
        resetsAt: json['resetsAt'] == null ? null : DateTime.parse(json['resetsAt'] as String),
      );
}

/// The signed-in user's service tier from GET /users/info/service-tier.
class ServiceTierInfo {
  const ServiceTierInfo({required this.id, required this.name, required this.features, this.source, this.endsAt});

  /// "Free" or "Pro".
  final String id;
  final String name;

  /// How the tier was given ("Admin" or "Subscription"); null on Free.
  final String? source;
  final DateTime? endsAt;
  final Map<String, FeatureAllowance> features;

  bool get isFree => id == 'Free';

  bool isEnabled(String feature) => features[feature]?.isEnabled ?? false;

  /// The largest file the user may upload in bytes; null when the tier sets no limit.
  int? get uploadMaxBytes {
    final allowance = features[Features.uploadMaxSize];

    if (allowance == null) return null;

    return allowance.isEnabled ? allowance.limit : 0;
  }

  factory ServiceTierInfo.fromJson(Map<String, dynamic> json) => ServiceTierInfo(
        id: json['id'] as String,
        name: json['name'] as String,
        source: json['source'] as String?,
        endsAt: json['endsAt'] == null ? null : DateTime.parse(json['endsAt'] as String),
        features: {
          for (final feature in (json['features'] as List<dynamic>).map((e) => FeatureAllowance.fromJson(e as Map<String, dynamic>)))
            feature.feature: feature,
        },
      );
}
