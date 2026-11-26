import 'package:campus_mobile/core/utils/date_format.dart';
import 'package:campus_mobile/features/calendar/calendar_providers.dart';
import 'package:campus_mobile/features/calendar/data/models.dart';
import 'package:campus_mobile/features/calendar/reminders.dart';
import 'package:campus_mobile/features/calendar/widgets/invitations_section.dart';
import 'package:campus_mobile/features/calendar/widgets/session_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sessionJson({String? myStatus, bool canceled = false, String? location, String? onlineUrl}) => {
  'id': 's1',
  'conversationId': 'c1',
  'createdById': 'u1',
  'title': 'Exam prep',
  'location': location,
  'onlineUrl': onlineUrl,
  'startsAt': '2026-11-10T14:00:00+00:00',
  'endsAt': '2026-11-10T16:00:00+00:00',
  'isCanceled': canceled,
  'myStatus': myStatus,
  'participants': [
    {'userId': 'u1', 'displayName': 'Ana', 'avatarUrl': null, 'status': 'Going'},
    {'userId': 'u2', 'displayName': 'Nika', 'avatarUrl': null, 'status': 'Maybe'},
    {'userId': 'u3', 'displayName': 'Mari', 'avatarUrl': null, 'status': 'Declined'},
  ],
};

void main() {
  test('CalendarEvent parses a personal event and one linked to a study session', () {
    final personal = CalendarEvent.fromJson({
      'id': 'e1',
      'title': 'Calculus lecture',
      'startsAt': '2026-11-10T08:00:00+00:00',
      'endsAt': '2026-11-10T09:30:00+00:00',
      'isAllDay': false,
    });
    final linked = CalendarEvent.fromJson({
      'id': 'e2',
      'title': 'Exam prep',
      'startsAt': '2026-11-10T14:00:00+00:00',
      'endsAt': '2026-11-10T16:00:00+00:00',
      'isAllDay': false,
      'studySessionId': 's1',
    });

    expect(personal.isStudySession, isFalse);
    expect(personal.location, isNull);
    expect(linked.isStudySession, isTrue);
    expect(linked.startsAt.isUtc, isFalse);
  });

  test('StudySession parses responses and tells an online session from an in-person one', () {
    final inPerson = StudySession.fromJson(_sessionJson(myStatus: 'Going', location: 'Library'));
    final online = StudySession.fromJson(_sessionJson(onlineUrl: 'https://meet.example.com/x'));

    expect(inPerson.myStatus, RsvpStatus.going);
    expect(inPerson.goingCount, 1);
    expect(inPerson.withStatus(RsvpStatus.maybe).single.displayName, 'Nika');
    expect(inPerson.isOnline, isFalse);
    expect(inPerson.place, 'Library');
    expect(online.myStatus, isNull);
    expect(online.isOnline, isTrue);
    expect(online.place, 'https://meet.example.com/x');
  });

  test('RsvpStatus maps to the API values', () {
    expect(RsvpStatus.parse('Declined'), RsvpStatus.declined);
    expect(RsvpStatus.declined.apiValue, 'Declined');
    expect(RsvpStatus.declined.label, "Can't go");
  });

  test('startOfWeek returns the Monday at midnight', () {
    // Wednesday 11 November 2026.
    expect(startOfWeek(DateTime(2026, 11, 11, 15, 30)), DateTime(2026, 11, 9));
    expect(startOfWeek(DateTime(2026, 11, 9)), DateTime(2026, 11, 9));
    // Sunday belongs to the week that started the Monday before.
    expect(startOfWeek(DateTime(2026, 11, 15)), DateTime(2026, 11, 9));
  });

  test('addDays crosses month ends', () {
    expect(addDays(DateTime(2026, 11, 28), 5), DateTime(2026, 12, 3));
    expect(addDays(DateTime(2026, 11, 3), -5), DateTime(2026, 10, 29));
  });

  test('formatShortDate says Today and Tomorrow', () {
    final now = DateTime(2026, 11, 10, 12);

    expect(formatShortDate(DateTime(2026, 11, 10, 18), now: now), 'Today');
    expect(formatShortDate(DateTime(2026, 11, 11, 9), now: now), 'Tomorrow');
    expect(formatShortDate(DateTime(2026, 11, 13, 9), now: now), 'Fri 13 Nov');
  });

  test('formatStartsIn counts down and stops once started', () {
    final now = DateTime(2026, 11, 10, 12);

    expect(formatStartsIn(DateTime(2026, 11, 10, 12, 25), now), 'in 25 min');
    expect(formatStartsIn(DateTime(2026, 11, 10, 15), now), 'in 3 h');
    expect(formatStartsIn(DateTime(2026, 11, 12, 12), now), 'in 2 days');
    expect(formatStartsIn(DateTime(2026, 11, 10, 11), now), isNull);
  });

  test('formatReminder names how long before the start', () {
    expect(formatReminder(0), 'At start time');
    expect(formatReminder(15), '15 min before');
    expect(formatReminder(90), '90 min before');
    expect(formatReminder(60), '1 h before');
    expect(formatReminder(24 * 60), '1 day before');
    expect(formatReminder(2 * 24 * 60), '2 days before');
  });

  test('formatReminder for all-day events names the day and the time', () {
    expect(formatReminder(-9 * 60, allDay: true), 'On the day at 9:00');
    expect(formatReminder(15 * 60, allDay: true), '1 day before at 9:00');
    expect(formatReminder(39 * 60, allDay: true), '2 days before at 9:00');
    expect(formatReminder(0, allDay: true), 'On the day at 0:00');
    expect(formatReminder(-(8 * 60 + 30), allDay: true), 'On the day at 8:30');
  });

  testWidgets('SessionCard shows the title, the people going and my answer', (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionCard(
            session: StudySession.fromJson(_sessionJson(myStatus: 'Going', location: 'Library')),
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Exam prep'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('1 going'), findsOneWidget);
    expect(find.text('Going'), findsOneWidget);

    await tester.tap(find.text('Exam prep'));

    expect(tapped, isTrue);
  });

  testWidgets('RsvpSelector reports the tapped answer', (tester) async {
    RsvpStatus? chosen;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RsvpSelector(current: RsvpStatus.going, onChanged: (status) => chosen = status),
        ),
      ),
    );

    await tester.tap(find.text("Can't go"));

    expect(chosen, RsvpStatus.declined);
  });

  test('RsvpStatus parses Invited, which people can not answer with', () {
    expect(RsvpStatus.parse('Invited'), RsvpStatus.invited);
    expect(RsvpStatus.answers, [RsvpStatus.going, RsvpStatus.maybe, RsvpStatus.declined]);
  });

  testWidgets('RsvpSelector only offers the three answers', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RsvpSelector(current: null, onChanged: (_) {})),
      ),
    );

    expect(find.text('Going'), findsOneWidget);
    expect(find.text('Maybe'), findsOneWidget);
    expect(find.text("Can't go"), findsOneWidget);
    expect(find.text('Invited'), findsNothing);
  });

  testWidgets('SessionCard asks an invited person to respond', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionCard(
            session: StudySession.fromJson(_sessionJson(myStatus: 'Invited', location: 'Library')),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Respond'), findsOneWidget);
    expect(find.text('Invited'), findsNothing);
  });

  testWidgets('InvitationsSection lists invitations with who sent them, and hides when there are none', (tester) async {
    final invited = StudySession.fromJson(_sessionJson(myStatus: 'Invited', location: 'Library'));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionInvitationsProvider.overrideWith((ref) async => [invited]),
        ],
        child: const MaterialApp(home: Scaffold(body: InvitationsSection())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 invitation'), findsOneWidget);
    expect(find.text('Exam prep'), findsOneWidget);
    expect(find.textContaining('from Ana'), findsOneWidget);
    expect(find.text('Going'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [sessionInvitationsProvider.overrideWith((ref) async => const <StudySession>[])],
        child: const MaterialApp(home: Scaffold(body: InvitationsSection())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('invitation'), findsNothing);
  });
}
