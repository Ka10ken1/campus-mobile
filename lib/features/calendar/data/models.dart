import '../../../core/utils/date_format.dart';

enum RsvpStatus {
  going(1, 'Going', 'Going'),
  maybe(2, 'Maybe', 'Maybe'),
  declined(3, 'Declined', "Can't go"),
  invited(4, 'Invited', 'Invited');

  const RsvpStatus(this.id, this.apiValue, this.label);

  /// What a person can answer; being invited is only ever set by someone else.
  static const answers = [going, maybe, declined];

  final int id;
  final String apiValue;
  final String label;

  static RsvpStatus parse(String value) => RsvpStatus.values.firstWhere((x) => x.apiValue == value);
}

class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.isAllDay,
    this.notes,
    this.location,
    this.reminderMinutesBefore,
    this.studySessionId,
  });

  final String id;
  final String title;
  final String? notes;
  final String? location;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isAllDay;
  final int? reminderMinutesBefore;

  /// Set when this entry comes from a study session; those are changed through the session.
  final String? studySessionId;

  bool get isStudySession => studySessionId != null;

  factory CalendarEvent.fromJson(Map<String, dynamic> json) => CalendarEvent(
    id: json['id'] as String,
    title: json['title'] as String,
    notes: json['notes'] as String?,
    location: json['location'] as String?,
    startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
    endsAt: DateTime.parse(json['endsAt'] as String).toLocal(),
    isAllDay: json['isAllDay'] as bool,
    reminderMinutesBefore: json['reminderMinutesBefore'] as int?,
    studySessionId: json['studySessionId'] as String?,
  );

  /// Whether any part of the event falls on [day].
  bool overlapsDay(DateTime day) {
    final start = dateOnly(day);
    final end = addDays(start, 1);

    return startsAt.isBefore(end) && endsAt.isAfter(start);
  }
}

class SessionParticipant {
  const SessionParticipant({required this.userId, required this.displayName, required this.status, this.avatarUrl});

  final String userId;
  final String displayName;
  final String? avatarUrl;
  final RsvpStatus status;

  factory SessionParticipant.fromJson(Map<String, dynamic> json) => SessionParticipant(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
    avatarUrl: json['avatarUrl'] as String?,
    status: RsvpStatus.parse(json['status'] as String),
  );
}

class StudySession {
  const StudySession({
    required this.id,
    required this.conversationId,
    required this.createdById,
    required this.title,
    required this.startsAt,
    required this.endsAt,
    required this.isCanceled,
    required this.participants,
    this.location,
    this.onlineUrl,
    this.myStatus,
  });

  final String id;
  final String conversationId;
  final String createdById;
  final String title;
  final String? location;
  final String? onlineUrl;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool isCanceled;
  final RsvpStatus? myStatus;
  final List<SessionParticipant> participants;

  bool get isOnline => onlineUrl != null && location == null;

  /// The place to show: the address if there is one, otherwise the link.
  String get place => location ?? onlineUrl ?? '';

  List<SessionParticipant> withStatus(RsvpStatus status) => participants.where((x) => x.status == status).toList();

  int get goingCount => withStatus(RsvpStatus.going).length;

  factory StudySession.fromJson(Map<String, dynamic> json) => StudySession(
    id: json['id'] as String,
    conversationId: json['conversationId'] as String,
    createdById: json['createdById'] as String,
    title: json['title'] as String,
    location: json['location'] as String?,
    onlineUrl: json['onlineUrl'] as String?,
    startsAt: DateTime.parse(json['startsAt'] as String).toLocal(),
    endsAt: DateTime.parse(json['endsAt'] as String).toLocal(),
    isCanceled: json['isCanceled'] as bool,
    myStatus: json['myStatus'] == null ? null : RsvpStatus.parse(json['myStatus'] as String),
    participants: (json['participants'] as List<dynamic>)
        .map((e) => SessionParticipant.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}
