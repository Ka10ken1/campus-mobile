import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/signalr_client.dart';

import '../../../core/network/api_client.dart';
import '../../../core/config.dart';
import '../../connections/data/models.dart';
import 'models.dart';

/// The live connection to the API's chat hub. It only listens; sending goes through REST.
class ChatRealtime {
  ChatRealtime(this._client);

  final ApiClient _client;

  final _messages = StreamController<ChatMessage>.broadcast();
  final _messageUpdates = StreamController<ChatMessage>.broadcast();
  final _reads = StreamController<ConversationRead>.broadcast();
  final _requestReceived = StreamController<ConnectionEvent>.broadcast();
  final _requestAccepted = StreamController<ConnectionEvent>.broadcast();
  final _connectionChanged = StreamController<String>.broadcast();
  final _groupChanged = StreamController<String>.broadcast();
  final _sessionInvited = StreamController<String>.broadcast();
  final _serviceTierChanged = StreamController<void>.broadcast();
  final _resynced = StreamController<void>.broadcast();

  /// True while the live connection is down (reconnecting or retrying), so screens can say so.
  /// Stays false until the first connection attempt fails, to avoid a flash of "offline" on launch.
  final offline = ValueNotifier<bool>(false);

  HubConnection? _connection;
  Timer? _retry;
  var _wanted = false;
  var _everConnected = false;

  Stream<ChatMessage> get messages => _messages.stream;

  /// A message was edited, deleted or reacted to; carries the whole message as it is now.
  Stream<ChatMessage> get messageUpdates => _messageUpdates.stream;

  Stream<ConversationRead> get reads => _reads.stream;

  /// Someone sent me a connection request; [ConnectionEvent.userId] is the sender.
  Stream<ConnectionEvent> get connectionRequestReceived => _requestReceived.stream;

  /// Someone accepted my connection request; [ConnectionEvent.userId] is who accepted.
  Stream<ConnectionEvent> get connectionRequestAccepted => _requestAccepted.stream;

  /// A connection with this user was removed or a request from them was cancelled.
  Stream<String> get connectionChanged => _connectionChanged.stream;

  /// A group I'm in (or was just removed from) was created, changed or deleted; carries its conversation id.
  Stream<String> get groupChanged => _groupChanged.stream;

  /// Someone invited me to a study session; carries the session id.
  Stream<String> get studySessionInvited => _sessionInvited.stream;

  /// An admin gave me a service tier or took it away.
  Stream<void> get serviceTierChanged => _serviceTierChanged.stream;

  /// Fires after the connection comes back, since events may have been missed while it was down.
  Stream<void> get resynced => _resynced.stream;

  Future<void> connect() async {
    _wanted = true;

    if (_connection != null) return;

    final connection = HubConnectionBuilder()
        .withUrl('${AppConfig.apiUrl}/hubs/chat', options: HttpConnectionOptions(accessTokenFactory: _accessToken))
        .withAutomaticReconnect(retryDelays: [0, 2000, 5000, 10000, 30000])
        .build();

    connection.on('MessageReceived', _safely((args) {
      _messages.add(ChatMessage.fromJson(args!.first as Map<String, dynamic>));
    }));
    connection.on('MessageUpdated', _safely((args) {
      _messageUpdates.add(ChatMessage.fromJson(args!.first as Map<String, dynamic>));
    }));
    connection.on('ConversationRead', _safely((args) {
      _reads.add(ConversationRead.fromJson(args!.first as Map<String, dynamic>));
    }));
    connection.on('GroupChanged', _safely((args) {
      _groupChanged.add(args!.first as String);
    }));
    connection.on('StudySessionInvited', _safely((args) {
      _sessionInvited.add((args!.first as Map<String, dynamic>)['sessionId'] as String);
    }));
    connection.on('ConnectionRequestReceived', _safely((args) {
      _requestReceived.add(ConnectionEvent.fromJson(args!.first as Map<String, dynamic>));
    }));
    connection.on('ConnectionRequestAccepted', _safely((args) {
      _requestAccepted.add(ConnectionEvent.fromJson(args!.first as Map<String, dynamic>));
    }));
    connection.on('ConnectionChanged', _safely((args) {
      _connectionChanged.add((args!.first as Map<String, dynamic>)['userId'] as String);
    }));
    connection.on('ServiceTierChanged', _safely((_) {
      _serviceTierChanged.add(null);
    }));
    connection.onreconnecting(({error}) => offline.value = true);
    connection.onreconnected(({connectionId}) {
      offline.value = false;
      _resynced.add(null);
    });
    // The built-in reconnect gives up after its last delay; keep trying slowly after that.
    connection.onclose(({error}) {
      if (_wanted) offline.value = true;
      _scheduleRetry();
    });

    _connection = connection;

    await _start();
  }

  Future<void> disconnect() async {
    _wanted = false;
    _everConnected = false;
    offline.value = false;
    _retry?.cancel();

    final connection = _connection;
    _connection = null;

    await connection?.stop();
  }

  Future<void> _start() async {
    final connection = _connection;

    if (!_wanted || connection == null || connection.state != HubConnectionState.Disconnected) return;

    try {
      await connection.start();

      offline.value = false;
      if (_everConnected) _resynced.add(null);
      _everConnected = true;
    } catch (_) {
      offline.value = true;
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    if (!_wanted) return;

    _retry?.cancel();
    _retry = Timer(const Duration(seconds: 15), _start);
  }

  /// A malformed event from the server must not throw inside the socket callback; drop it instead.
  MethodInvocationFunc _safely(void Function(List<Object?>? args) handler) {
    return (args) {
      try {
        handler(args);
      } catch (e) {
        if (kDebugMode) debugPrint('Ignored malformed chat event: $e');
      }
    };
  }

  Future<String> _accessToken() async => await _client.freshAccessToken() ?? '';
}
