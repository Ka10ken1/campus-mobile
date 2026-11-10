/// My connection with another student, or a request between us that is still pending.
class ProfileConnection {
  const ProfileConnection({required this.requestId, required this.isAccepted, required this.isIncoming});

  final String requestId;
  final bool isAccepted;

  /// They sent it to me.
  final bool isIncoming;

  factory ProfileConnection.fromJson(Map<String, dynamic> json) => ProfileConnection(
        requestId: json['requestId'] as String,
        isAccepted: json['status'] == 'Accepted',
        isIncoming: json['direction'] == 'Incoming',
      );
}

class ConnectionRequest {
  const ConnectionRequest({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.createdAt,
    this.avatarUrl,
  });

  final String id;
  final String userId;
  final String displayName;
  final String? avatarUrl;
  final DateTime createdAt;

  factory ConnectionRequest.fromJson(Map<String, dynamic> json) => ConnectionRequest(
    id: json['id'] as String,
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
    avatarUrl: json['avatarUrl'] as String?,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}

class Connection {
  const Connection({required this.userId, required this.displayName, required this.connectedAt, this.avatarUrl});

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final DateTime connectedAt;

  factory Connection.fromJson(Map<String, dynamic> json) => Connection(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
    avatarUrl: json['avatarUrl'] as String?,
    connectedAt: DateTime.parse(json['connectedAt'] as String),
  );
}

class ConnectionEvent {
  const ConnectionEvent({required this.requestId, required this.userId, required this.displayName});

  final String requestId;
  final String userId;
  final String displayName;

  factory ConnectionEvent.fromJson(Map<String, dynamic> json) => ConnectionEvent(
        requestId: json['requestId'] as String,
        userId: json['userId'] as String,
        displayName: json['displayName'] as String,
      );
}
