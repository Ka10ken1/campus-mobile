import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_tokens.dart';

/// Keeps the access token in memory and only persists the refresh token.
class TokenStorage {
  TokenStorage([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _refreshTokenKey = 'refresh_token';

  final FlutterSecureStorage _storage;
  String? _accessToken;
  DateTime? _accessTokenExpiresAt;

  String? get accessToken => _accessToken;

  DateTime? get accessTokenExpiresAt => _accessTokenExpiresAt;

  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<void> save(AuthTokens tokens) async {
    _accessToken = tokens.accessToken;
    _accessTokenExpiresAt = tokens.accessTokenExpiresAt;
    await _storage.write(key: _refreshTokenKey, value: tokens.refreshToken);
  }

  Future<void> clear() async {
    _accessToken = null;
    _accessTokenExpiresAt = null;
    await _storage.delete(key: _refreshTokenKey);
  }
}
