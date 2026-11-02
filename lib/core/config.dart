import 'package:flutter/foundation.dart';

class AppConfig {
  static const _apiUrlOverride = String.fromEnvironment('API_URL');

  /// Web client ID of the Google project; must match the audience the API validates.
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  static String get apiUrl {
    if (_apiUrlOverride.isNotEmpty) return _apiUrlOverride;

    // The Android emulator reaches the host machine at 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://localhost:5070';
    }

    return 'http://localhost:5070';
  }
}
