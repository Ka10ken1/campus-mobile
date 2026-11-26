import 'package:campus_mobile/features/connections/data/models.dart';
import 'package:campus_mobile/features/discover/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StudentProfile has no connection unless the API sends one', () {
    final json = {
      'id': 'u1',
      'displayName': 'Ana',
      'interests': <String>[],
      'isStudent': true,
      'isBlocked': false,
      'canMessage': false,
    };

    expect(StudentProfile.fromJson(json).connection, isNull);
    expect(StudentProfile.fromJson({...json, 'connection': null}).connection, isNull);
  });

  test('StudentProfile reads a pending incoming and an accepted connection', () {
    final json = {
      'id': 'u1',
      'displayName': 'Ana',
      'interests': <String>[],
      'isStudent': true,
      'isBlocked': false,
      'canMessage': false,
    };

    final incoming = StudentProfile.fromJson({
      ...json,
      'connection': {'requestId': 'r1', 'status': 'Pending', 'direction': 'Incoming'},
    }).connection!;
    final accepted = StudentProfile.fromJson({
      ...json,
      'connection': {'requestId': 'r2', 'status': 'Accepted', 'direction': 'Outgoing'},
    }).connection!;

    expect(incoming.requestId, 'r1');
    expect(incoming.isAccepted, isFalse);
    expect(incoming.isIncoming, isTrue);
    expect(accepted.isAccepted, isTrue);
    expect(accepted.isIncoming, isFalse);
  });

  test('ConnectionRequest and Connection parse API responses', () {
    final request = ConnectionRequest.fromJson({
      'id': 'r1',
      'userId': 'u1',
      'displayName': 'Ana',
      'status': 'Pending',
      'createdAt': '2026-11-02T10:00:00+00:00',
    });
    final connection = Connection.fromJson({
      'userId': 'u1',
      'displayName': 'Ana',
      'connectedAt': '2026-11-02T10:00:00+00:00',
    });

    expect(request.id, 'r1');
    expect(request.avatarUrl, isNull);
    expect(connection.userId, 'u1');
  });

  test('ConnectionEvent parses the hub payload', () {
    final event = ConnectionEvent.fromJson({'requestId': 'r1', 'userId': 'u1', 'displayName': 'Nino'});

    expect(event.requestId, 'r1');
    expect(event.userId, 'u1');
    expect(event.displayName, 'Nino');
  });
}
