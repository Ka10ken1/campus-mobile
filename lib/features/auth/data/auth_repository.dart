import '../../../core/network/api_client.dart';
import '../../../core/auth/auth_tokens.dart';
import '../../../core/auth/token_storage.dart';

class AuthRepository {
  AuthRepository(this._client, this._tokens);

  final ApiClient _client;
  final TokenStorage _tokens;

  /// Uses the stored refresh token to start a session. Returns false if there is none.
  Future<bool> restoreSession() async => await _client.refresh() != null;

  Future<void> loginWithGoogle(String idToken) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/auth/external',
      data: {'provider': 'Google', 'idToken': idToken},
      options: unauthenticated,
    );

    await _tokens.save(AuthTokens.fromJson(response.data!));
  }

  Future<void> logout() async {
    final refreshToken = await _tokens.readRefreshToken();

    try {
      if (refreshToken != null) {
        await _client.dio.post<void>(
          '/auth/logout',
          data: {'refreshToken': refreshToken},
          options: unauthenticated,
        );
      }
    } catch (_) {
      // Signing out locally must work even when the server can't be reached.
    } finally {
      await _tokens.clear();
    }
  }
}
