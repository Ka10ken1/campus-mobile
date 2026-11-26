import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../shared/models/user.dart';

/// The last known signed-in user, so the app can open straight into home while the session refreshes.
class SessionCache {
  SessionCache([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _userKey = 'session_user';

  final FlutterSecureStorage _storage;

  Future<UserInfo?> read() async {
    try {
      final raw = await _storage.read(key: _userKey);

      return raw == null ? null : UserInfo.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // An unreadable or outdated copy just means a normal, uncached start.
      await clear();
      return null;
    }
  }

  Future<void> save(UserInfo user) => _storage.write(key: _userKey, value: jsonEncode(user.toJson()));

  Future<void> clear() => _storage.delete(key: _userKey);
}
