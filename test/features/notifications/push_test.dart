import 'package:campus_mobile/features/notifications/data/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('A tapped notification opens the screen it is about', () {
    expect(routeForPush({'type': 'message', 'conversationId': 'c1'}), '/chats/c1');
    expect(routeForPush({'type': 'connection_request', 'userId': 'u1'}), '/profile/connections');
    expect(routeForPush({'type': 'connection_accepted', 'userId': 'u1'}), '/discover/u1');
    expect(routeForPush({'type': 'study_session', 'sessionId': 's1'}), '/plan/session/s1');
    expect(routeForPush({'type': 'calendar_reminder', 'eventId': 'e1'}), '/plan');
    expect(routeForPush({'type': 'calendar_reminder', 'eventId': 'e1', 'studySessionId': 's1'}), '/plan/session/s1');
    expect(routeForPush({'type': 'study_plan_reminder', 'studyPlanId': 'p1'}), '/study/p1');
  });

  test('A notification without a usable destination opens nothing', () {
    expect(routeForPush({}), isNull);
    expect(routeForPush({'type': 'message'}), isNull);
    expect(routeForPush({'type': 'unknown', 'conversationId': 'c1'}), isNull);
    expect(routeForPush({'type': 'message', 'conversationId': 5}), isNull);
  });
}
