import 'package:campus_mobile/features/calendar/calendar_providers.dart';
import 'package:campus_mobile/core/utils/date_format.dart';
import 'package:campus_mobile/features/calendar/data/models.dart';
import 'package:campus_mobile/features/calendar/screens/plan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Plan shows today\'s events, marks a study session, and an empty day says so', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final events = [
      CalendarEvent(
        id: 'e1',
        title: 'Calculus lecture',
        startsAt: today.add(const Duration(hours: 8)),
        endsAt: today.add(const Duration(hours: 9, minutes: 30)),
        isAllDay: false,
        location: 'Room 4',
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
        overrides: [calendarEventsProvider.overrideWith((ref, weekStart) async => events)],
        child: const MaterialApp(home: PlanScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('Calculus lecture'), findsOneWidget);
    expect(find.text('Room 4'), findsOneWidget);
    expect(find.text('Exam prep'), findsOneWidget);
    expect(find.text('Study session'), findsOneWidget);
    expect(find.text('2 events'), findsOneWidget);
    expect(find.text('Add event'), findsOneWidget);
  });

  testWidgets('Plan offers to add an event when the day is empty', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarEventsProvider.overrideWith((ref, weekStart) async => const <CalendarEvent>[]),
          sessionInvitationsProvider.overrideWith((ref) async => const <StudySession>[]),
        ],
        child: const MaterialApp(home: PlanScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('A free day'), findsOneWidget);
    expect(find.text('Add event'), findsNWidgets(2));
  });

  testWidgets('Week view lists every day, collapses empty ones, and a day header opens that day', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final events = [
      CalendarEvent(
        id: 'e1',
        title: 'Calculus lecture',
        startsAt: today.add(const Duration(hours: 8)),
        endsAt: today.add(const Duration(hours: 9)),
        isAllDay: false,
      ),
    ];

    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [calendarEventsProvider.overrideWith((ref, weekStart) async => events)],
        child: const MaterialApp(home: PlanScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();

    expect(find.text('Calculus lecture'), findsOneWidget);
    expect(find.text('1 event'), findsOneWidget);
    // Six of the seven days have nothing on them.
    expect(find.text('Free'), findsNWidgets(6));

    await tester.tap(find.text('Free').first);
    await tester.pumpAndSettle();

    // Back in the day view, on a day that is not today and has nothing on it.
    expect(find.text('Free'), findsNothing);
    expect(find.text('Nothing planned'), findsOneWidget);
  });

  Future<void> pumpPlan(WidgetTester tester, List<CalendarEvent> events) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarEventsProvider.overrideWith((ref, weekStart) async => events),
          sessionInvitationsProvider.overrideWith((ref) async => const <StudySession>[]),
          calendarMonthProvider.overrideWith((ref, monthStart) async => events),
        ],
        child: const MaterialApp(home: PlanScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('Month view shows the grid, and tapping a day opens its agenda', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final other = DateTime(now.year, now.month, today.day == 15 ? 16 : 15);

    await pumpPlan(tester, [
      CalendarEvent(
        id: 'e1',
        title: 'Calculus lecture',
        startsAt: today.add(const Duration(hours: 8)),
        endsAt: today.add(const Duration(hours: 9)),
        isAllDay: false,
      ),
    ]);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();

    // The weekday initials head the grid and today's agenda is still below it.
    expect(find.text('M'), findsOneWidget);
    expect(find.text('S'), findsNWidgets(2));
    expect(find.text('Calculus lecture'), findsOneWidget);

    await tester.tap(find.text('${other.day}'));
    await tester.pumpAndSettle();

    expect(find.text(formatLongDate(other)), findsOneWidget);
    expect(find.text('Calculus lecture'), findsNothing);
  });

  testWidgets('The chosen view is remembered and restored', (tester) async {
    await pumpPlan(tester, const []);

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();

    expect((await SharedPreferences.getInstance()).getString('plan_view'), 'month');

    // A new visit opens on what was chosen last time.
    SharedPreferences.setMockInitialValues({'plan_view': 'week'});

    await tester.pumpWidget(const SizedBox());
    await pumpPlan(tester, const []);

    expect(find.text('Nothing planned this week'), findsNothing);
    expect(find.text('Free'), findsNothing);
    expect(find.text('Nothing planned'), findsOneWidget);
  });
}
