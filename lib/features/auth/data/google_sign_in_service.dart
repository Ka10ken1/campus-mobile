import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/config.dart';

/// Thrown when the user dismisses the Google account picker.
class SignInCancelled implements Exception {}

class GoogleSignInService {
  bool _initialized = false;

  /// Shows the Google account picker and returns an ID token for the API.
  Future<String> signIn() async {
    if (AppConfig.googleServerClientId.isEmpty) {
      throw ApiException(message: 'Google sign-in is not configured. Set GOOGLE_SERVER_CLIENT_ID.');
    }

    final googleSignIn = GoogleSignIn.instance;

    if (!googleSignIn.supportsAuthenticate()) {
      throw ApiException(message: 'Google sign-in is not supported on this platform.');
    }

    if (!_initialized) {
      await googleSignIn.initialize(serverClientId: AppConfig.googleServerClientId);
      _initialized = true;
    }

    try {
      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;

      if (idToken == null) {
        throw ApiException(message: 'Google did not return an ID token.');
      }

      return idToken;
    } on GoogleSignInException catch (e) {
      if (kDebugMode) debugPrint('Google sign-in failed: code=${e.code} description=${e.description}');

      if (e.code == GoogleSignInExceptionCode.canceled) throw SignInCancelled();

      throw ApiException(message: 'Google sign-in failed. Please try again.');
    }
  }

  Future<void> signOut() async {
    if (_initialized) await GoogleSignIn.instance.signOut();
  }
}
