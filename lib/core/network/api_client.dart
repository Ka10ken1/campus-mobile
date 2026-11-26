import 'dart:async';

import 'package:dio/dio.dart';

import '../auth/auth_tokens.dart';
import '../config.dart';
import '../auth/token_storage.dart';

const _skipAuth = 'skipAuth';
const _retried = 'retried';

/// Options for endpoints that must not carry a bearer token or trigger a refresh.
final unauthenticated = Options(extra: {_skipAuth: true});

class ApiClient {
  ApiClient(this._tokens) {
    final options = BaseOptions(
      baseUrl: AppConfig.apiUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
    );

    dio = Dio(options);
    // Bare client for refreshing, so it can't recurse into the interceptor below.
    _refreshDio = Dio(options);

    dio.interceptors.add(InterceptorsWrapper(onRequest: _onRequest, onError: _onError));
  }

  final TokenStorage _tokens;
  late final Dio dio;
  late final Dio _refreshDio;
  final _sessionExpired = StreamController<void>.broadcast();
  Future<AuthTokens?>? _refreshing;

  /// Fires when the refresh token is rejected and the user has to sign in again.
  Stream<void> get sessionExpired => _sessionExpired.stream;

  /// Refreshes the session. Returns null if there is no valid refresh token.
  /// Concurrent callers share one request, because the API rotates refresh tokens.
  Future<AuthTokens?> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  /// An access token that is valid for at least another minute, refreshing first if needed.
  /// For connections that can't retry on 401 themselves, like the chat socket.
  Future<String?> freshAccessToken() async {
    final token = _tokens.accessToken;
    final expiresAt = _tokens.accessTokenExpiresAt;

    if (token != null && expiresAt != null && expiresAt.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      return token;
    }

    return (await refresh())?.accessToken;
  }

  Future<AuthTokens?> _refresh() async {
    final refreshToken = await _tokens.readRefreshToken();

    if (refreshToken == null) return null;

    try {
      final response = await _refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final tokens = AuthTokens.fromJson(response.data!);

      await _tokens.save(tokens);

      return tokens;
    } on DioException catch (e) {
      final status = e.response?.statusCode;

      // Only a rejected token ends the session; network errors may be transient.
      if (status == 400 || status == 401) {
        await _tokens.clear();
        return null;
      }

      rethrow;
    }
  }

  Future<void> _onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    var token = _tokens.accessToken;

    // On a cached start the first screens load while the session is still refreshing.
    if (token == null && _refreshing != null && options.extra[_skipAuth] != true) {
      try {
        token = (await _refreshing)?.accessToken;
      } catch (_) {}
    }

    if (token != null && options.extra[_skipAuth] != true) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  Future<void> _onError(DioException error, ErrorInterceptorHandler handler) async {
    final options = error.requestOptions;

    if (error.response?.statusCode != 401 || options.extra[_skipAuth] == true || options.extra[_retried] == true) {
      return handler.next(error);
    }

    try {
      // Another request may already have refreshed the token while this one was in flight.
      final current = _tokens.accessToken;
      final alreadyRefreshed = current != null && options.headers['Authorization'] != 'Bearer $current';
      final accessToken = alreadyRefreshed ? current : (await refresh())?.accessToken;

      if (accessToken == null) {
        _sessionExpired.add(null);
        return handler.next(error);
      }

      options.extra[_retried] = true;
      options.headers['Authorization'] = 'Bearer $accessToken';

      handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
