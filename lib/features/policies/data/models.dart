import '../../../core/config.dart';

/// A version of the privacy policy or terms of service the user is asked to accept.
class Policy {
  const Policy({
    required this.id,
    required this.type,
    required this.title,
    required this.slug,
    required this.version,
    required this.publishedAt,
  });

  final String id;
  final String type;
  final String title;
  final String slug;
  final int version;
  final DateTime publishedAt;

  /// The public page the API serves for this policy.
  Uri get url => policyUrl(slug);

  factory Policy.fromJson(Map<String, dynamic> json) => Policy(
        id: json['id'] as String,
        type: json['type'] as String,
        title: json['title'] as String,
        slug: json['slug'] as String,
        version: json['version'] as int,
        publishedAt: DateTime.parse(json['publishedAt'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'slug': slug,
        'version': version,
        'publishedAt': publishedAt.toIso8601String(),
      };
}

const privacyPolicySlug = 'privacy-policy';
const termsOfServiceSlug = 'terms-of-service';

Uri policyUrl(String slug) => Uri.parse('${AppConfig.apiUrl}/policies/$slug');
