import '../../../core/network/api_client.dart';
import 'models.dart';

class CalendarRepository {
  CalendarRepository(this._client);

  final ApiClient _client;

  /// Events overlapping [from, to). The API allows at most 62 days at a time.
  Future<List<CalendarEvent>> getEvents(DateTime from, DateTime to) async {
    final response = await _client.dio.get<List<dynamic>>(
      '/calendar/events',
      queryParameters: {'from': from.toUtc().toIso8601String(), 'to': to.toUtc().toIso8601String()},
    );

    return response.data!.map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> createEvent({
    required String title,
    String? notes,
    String? location,
    required DateTime startsAt,
    required DateTime endsAt,
    required bool isAllDay,
    int? reminderMinutesBefore,
  }) => _client.dio.post<void>(
    '/calendar/events',
    data: _eventBody(title, notes, location, startsAt, endsAt, isAllDay, reminderMinutesBefore),
  );

  Future<void> updateEvent(
    String id, {
    required String title,
    String? notes,
    String? location,
    required DateTime startsAt,
    required DateTime endsAt,
    required bool isAllDay,
    int? reminderMinutesBefore,
  }) => _client.dio.put<void>(
    '/calendar/events/$id',
    data: _eventBody(title, notes, location, startsAt, endsAt, isAllDay, reminderMinutesBefore),
  );

  Future<void> deleteEvent(String id) => _client.dio.delete<void>('/calendar/events/$id');

  Future<List<StudySession>> getConversationSessions(String conversationId) async {
    final response = await _client.dio.get<List<dynamic>>('/conversations/$conversationId/study-sessions');

    return response.data!.map((e) => StudySession.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Upcoming sessions I've been invited to and haven't answered yet.
  Future<List<StudySession>> getInvitations() async {
    final response = await _client.dio.get<List<dynamic>>('/study-sessions/invitations');

    return response.data!.map((e) => StudySession.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<StudySession> getSession(String id) async {
    final response = await _client.dio.get<Map<String, dynamic>>('/study-sessions/$id');

    return StudySession.fromJson(response.data!);
  }

  Future<StudySession> createSession({
    required String conversationId,
    required String title,
    String? location,
    String? onlineUrl,
    required DateTime startsAt,
    required DateTime endsAt,
    List<String> inviteeIds = const [],
  }) async {
    final response = await _client.dio.post<Map<String, dynamic>>(
      '/study-sessions',
      data: {
        'conversationId': conversationId,
        ..._sessionBody(title, location, onlineUrl, startsAt, endsAt),
        'inviteeIds': inviteeIds,
      },
    );

    return StudySession.fromJson(response.data!);
  }

  Future<StudySession> updateSession(
    String id, {
    required String title,
    String? location,
    String? onlineUrl,
    required DateTime startsAt,
    required DateTime endsAt,
  }) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/study-sessions/$id',
      data: _sessionBody(title, location, onlineUrl, startsAt, endsAt),
    );

    return StudySession.fromJson(response.data!);
  }

  Future<void> cancelSession(String id) => _client.dio.patch<void>('/study-sessions/$id/cancel');

  Future<StudySession> respond(String id, RsvpStatus status) async {
    final response = await _client.dio.put<Map<String, dynamic>>(
      '/study-sessions/$id/rsvp',
      data: {'status': status.apiValue},
    );

    return StudySession.fromJson(response.data!);
  }

  static Map<String, dynamic> _eventBody(
    String title,
    String? notes,
    String? location,
    DateTime startsAt,
    DateTime endsAt,
    bool isAllDay,
    int? reminderMinutesBefore,
  ) => {
    'title': title,
    'notes': notes,
    'location': location,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
    'isAllDay': isAllDay,
    'reminderMinutesBefore': reminderMinutesBefore,
  };

  static Map<String, dynamic> _sessionBody(
    String title,
    String? location,
    String? onlineUrl,
    DateTime startsAt,
    DateTime endsAt,
  ) => {
    'title': title,
    'location': location,
    'onlineUrl': onlineUrl,
    'startsAt': startsAt.toUtc().toIso8601String(),
    'endsAt': endsAt.toUtc().toIso8601String(),
  };
}
