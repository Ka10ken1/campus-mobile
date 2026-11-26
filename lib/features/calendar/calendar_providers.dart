import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../chat/chat_providers.dart';
import 'data/calendar_repository.dart';
import '../../core/utils/date_format.dart';
import 'data/models.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>(
  (ref) => CalendarRepository(ref.watch(apiClientProvider)),
);

/// My events for the seven days starting at [weekStart] (a local midnight).
final calendarEventsProvider = FutureProvider.autoDispose.family<List<CalendarEvent>, DateTime>(
  (ref, weekStart) => ref.watch(calendarRepositoryProvider).getEvents(weekStart, addDays(weekStart, 7)),
);

/// My events for the six-week grid that shows the month starting at [monthStart] (the 1st, at local midnight).
final calendarMonthProvider = FutureProvider.autoDispose.family<List<CalendarEvent>, DateTime>((ref, monthStart) {
  final from = startOfWeek(monthStart);

  return ref.watch(calendarRepositoryProvider).getEvents(from, addDays(from, 42));
});

final conversationSessionsProvider = FutureProvider.autoDispose.family<List<StudySession>, String>(
  (ref, conversationId) => ref.watch(calendarRepositoryProvider).getConversationSessions(conversationId),
);

/// Sessions I've been invited to and not answered, kept current by the chat hub.
final sessionInvitationsProvider = FutureProvider.autoDispose<List<StudySession>>((ref) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.studySessionInvited, realtime.resynced]);

  return ref.watch(calendarRepositoryProvider).getInvitations();
});

final studySessionProvider = FutureProvider.autoDispose.family<StudySession, String>(
  (ref, id) => ref.watch(calendarRepositoryProvider).getSession(id),
);

/// Reloads everything calendar related after a change; sessions show up in several places.
void refreshCalendar(WidgetRef ref) {
  ref.invalidate(calendarEventsProvider);
  ref.invalidate(calendarMonthProvider);
  ref.invalidate(conversationSessionsProvider);
  ref.invalidate(sessionInvitationsProvider);
  ref.invalidate(studySessionProvider);
}
