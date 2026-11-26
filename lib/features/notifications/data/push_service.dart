import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/network/api_client.dart';

/// Where a tapped notification should take the user, or null if it has no destination.
String? routeForPush(Map<String, dynamic> data) {
  String? value(String key) => data[key] is String ? data[key] as String : null;

  return switch (value('type')) {
    'message' => value('conversationId') == null ? null : '/chats/${value('conversationId')}',
    'connection_request' => '/profile/connections',
    'connection_accepted' => value('userId') == null ? null : '/discover/${value('userId')}',
    'study_session' => value('sessionId') == null ? null : '/plan/session/${value('sessionId')}',
    'calendar_reminder' => value('studySessionId') == null ? '/plan' : '/plan/session/${value('studySessionId')}',
    'study_plan_reminder' => value('studyPlanId') == null ? '/study' : '/study/${value('studyPlanId')}',
    _ => null,
  };
}

class PushService {
  PushService(this._client, [FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  static const _installationIdKey = 'installation_id';

  final ApiClient _client;
  final FlutterSecureStorage _storage;

  String? _token;
  StreamSubscription<String>? _refreshes;

  // Firebase is only set up where its config files exist, so everything here is a no-op without it.
  bool get _available => Firebase.apps.isNotEmpty;

  /// Asks for permission and gives the API this device's token so it can send notifications.
  Future<void> register() async {
    if (!_available) return;

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();

      if (settings.authorizationStatus == AuthorizationStatus.denied) return;

      // ignore: deprecated_member_use
      final token = await messaging.getToken();

      if (token != null) await _send(token);

      // ignore: deprecated_member_use
      _refreshes ??= messaging.onTokenRefresh.listen(_send);
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
  }

  /// Stops notifications for this device. Needs the user to still be signed in.
  Future<void> unregister() async {
    final token = _token;

    if (!_available || token == null) return;

    try {
      await _client.dio.post<void>('/devices/unregister', data: {'token': token});
      _token = null;
    } catch (e) {
      debugPrint('Push unregistration failed: $e');
    }
  }

  // A random secret that stays on this device, so the API can tell this installation from someone who only has its token.
  Future<String> _installationId() async {
    final existing = await _storage.read(key: _installationIdKey);

    if (existing != null) return existing;

    final random = Random.secure();
    final id = List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

    await _storage.write(key: _installationIdKey, value: id);

    return id;
  }

  Future<void> _send(String token) async {
    await _client.dio.put<void>(
      '/devices',
      data: {
        'token': token,
        'installationId': await _installationId(),
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'Ios' : 'Android',
      },
    );

    _token = token;
  }

  /// Notifications tapped while the app was in the background.
  Stream<Map<String, dynamic>> get opened =>
      _available ? FirebaseMessaging.onMessageOpenedApp.map((m) => m.data) : const Stream.empty();

  /// The notification that launched the app, if it was closed.
  Future<Map<String, dynamic>?> launchedBy() async {
    if (!_available) return null;

    return (await FirebaseMessaging.instance.getInitialMessage())?.data;
  }
}
