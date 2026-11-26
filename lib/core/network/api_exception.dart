import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException({
    required this.message,
    this.errorCode,
    this.statusCode,
    this.feature,
    this.limit,
    this.resetsAt,
  });

  final String message;

  /// Matches the API's `ErrorCode` enum, e.g. `Conflict` or `EntityNotFound`.
  final String? errorCode;
  final int? statusCode;

  /// Set when a service tier limit stopped the request: which feature, its limit, and when a quota frees up.
  final String? feature;
  final int? limit;
  final DateTime? resetsAt;

  bool get isServiceTierLimit => errorCode == 'ServiceTierLimitReached';

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;

    if (error is DioException) {
      final response = error.response;

      if (response == null) {
        return ApiException(message: "Can't reach the server. Check your connection and try again.");
      }

      final data = response.data;

      if (data is Map<String, dynamic>) {
        return ApiException(
          message: (data['detail'] ?? data['title'] ?? 'Something went wrong.') as String,
          errorCode: data['errorCode'] as String?,
          statusCode: response.statusCode,
          feature: data['feature'] as String?,
          limit: data['limit'] as int?,
          resetsAt: data['resetsAt'] == null ? null : DateTime.parse(data['resetsAt'] as String),
        );
      }

      return ApiException(message: 'Something went wrong.', statusCode: response.statusCode);
    }

    return ApiException(message: 'Something went wrong.');
  }

  @override
  String toString() => message;
}
