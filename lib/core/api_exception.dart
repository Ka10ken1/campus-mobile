import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException({required this.message, this.errorCode, this.statusCode});

  final String message;

  /// Matches the API's `ErrorCode` enum, e.g. `Conflict` or `EntityNotFound`.
  final String? errorCode;
  final int? statusCode;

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
        );
      }

      return ApiException(message: 'Something went wrong.', statusCode: response.statusCode);
    }

    return ApiException(message: 'Something went wrong.');
  }

  @override
  String toString() => message;
}
