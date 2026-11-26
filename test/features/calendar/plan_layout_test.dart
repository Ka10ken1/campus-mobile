import 'package:campus_mobile/features/calendar/calendar_providers.dart';
import 'package:campus_mobile/features/calendar/widgets/invitations_section.dart';
import 'package:campus_mobile/features/calendar/data/models.dart';
import 'package:campus_mobile/features/calendar/screens/plan_screen.dart';
import 'package:campus_mobile/features/calendar/widgets/session_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

StudySession _session({String id = 's1', String title = 'Exam prep', String status = 'Going'}) => StudySession.fromJson({
      'id': id,
      'conversationId': 'c1',
      'createdById': 'u1',
      'title': title,
      'location': 'University Library, second floor, study room number twelve',
      'onlineUrl': null,
      'startsAt': DateTime.now().add(const Duration(hours: 5)).toUtc().toIso8601String(),
      'endsAt': DateTime.now().add(const Duration(hours: 7)).toUtc().toIso8601String(),
      'isCanceled': false,
      'myStatus': status,
      'participants': [
        for (var i = 0; i < 7; i++)
          {'userId': 'u$i', 'displayName': 'Person number $i', 'avatarUrl': null, 'status': i == 0 ? 'Going' : 'Invited'},
      ],
    });

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final sizes = [const Size(320, 640), const Size(360, 740), const Size(411, 860)];
  final scales = [1.0, 1.3, 1.6];

  for (final view in ['day', 'week', 'month']) {
    for (final size in sizes) {
      for (final scale in scales) {
        testWidgets('plan $view at ${size.width}w x$scale', (tester) async {
          SharedPreferences.setMockInitialValues({'plan_view': view});
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final events = [
            CalendarEvent(
              id: 'e1',
              title: 'A really long title for a calculus lecture that keeps going and going',
              startsAt: today.add(const Duration(hours: 8)),
              endsAt: today.add(const Duration(hours: 9)),
              isAllDay: false,
              location: 'Building 4, room 213, north campus',
            ),
            CalendarEvent(
              id: 'e2',
              title: 'Exam prep',
              startsAt: today.add(const Duration(hours: 18)),
              endsAt: today.add(const Duration(hours: 20)),
              isAllDay: false,
              studySessionId: 's1',
            ),
          ];

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                calendarEventsProvider.overrideWith((ref, weekStart) async => events),
                calendarMonthProvider.overrideWith((ref, monthStart) async => events),
                sessionInvitationsProvider.overrideWith((ref) async => [_session(id: 'a', status: 'Invited'), _session(id: 'b')]),
              ],
              child: MaterialApp(
                home: MediaQuery(
                  data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
                  child: const PlanScreen(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Move to another day, which brings in the Today chip.
          final tomorrow = today.add(const Duration(days: 1));
          await tester.tap(find.text('${tomorrow.day}').first);
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  for (final scale in scales) {
    testWidgets('cards and invitations at 320w x$scale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sessionInvitationsProvider.overrideWith((ref) async => [_session(status: 'Invited')])],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: const Size(320, 900), textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: ListView(
                  children: [
                    const InvitationsSection(),
                    SessionCard(session: _session(title: 'A study session with a very very long title indeed'), onTap: () {}),
                    RsvpSelector(current: RsvpStatus.going, onChanged: (_) {}),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }
}
