import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/screens/login_screen.dart';
import '../features/auth/session_controller.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/calendar/screens/conversation_sessions_screen.dart';
import '../features/calendar/data/models.dart' show StudySession;
import '../features/calendar/screens/plan_screen.dart';
import '../features/calendar/screens/session_detail_screen.dart';
import '../features/calendar/screens/session_form_screen.dart';
import '../features/chat/screens/blocked_users_screen.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/chat/screens/chats_screen.dart';
import '../features/connections/screens/connections_screen.dart';
import '../features/discover/screens/discover_screen.dart';
import '../features/discover/data/models.dart' show ProfilePreview;
import '../features/discover/screens/student_profile_screen.dart';
import '../features/groups/screens/add_members_screen.dart';
import '../features/groups/screens/create_group_screen.dart';
import '../features/groups/screens/group_info_screen.dart';
import 'home_shell.dart';
import '../features/onboarding/screens/onboarding_screen.dart';
import '../features/policies/screens/policies_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/screens/leave_account_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/settings_screen.dart';
import '../features/study_plans/data/models.dart' show StudyPlan;
import '../features/study_plans/screens/plan_form_screen.dart';
import '../features/study_plans/screens/practice_screen.dart';
import '../features/study_plans/screens/question_form_screen.dart';
import '../features/study_plans/screens/study_plan_screen.dart';
import '../features/study_plans/screens/study_plans_screen.dart';
import '../features/study_plans/screens/topic_screen.dart';

// Pages pushed on this navigator cover the bottom navigation bar.
final _rootNavigatorKey = GlobalKey<NavigatorState>();

// Where a signed-in, enrolled user may be; anything else sends them to /discover.
const _homeLocations = ['/discover', '/chats', '/plan', '/study', '/profile'];

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);

  ref.listen(sessionProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final location = state.matchedLocation;

      if (!session.hasValue) return location == '/splash' ? null : '/splash';

      final user = session.requireValue;

      if (user == null) return location == '/login' ? null : '/login';

      if (user.pendingPolicies.isNotEmpty) return location == '/policies' ? null : '/policies';

      // isStudent only means a university email is verified; the app needs an active enrollment.
      if (user.currentEnrollment == null) return location == '/onboarding' ? null : '/onboarding';

      final atHome = _homeLocations.any((home) => location == home || location.startsWith('$home/'));

      return atHome ? null : '/discover';
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/policies', builder: (_, _) => const PoliciesScreen()),
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, navigationShell) => HomeShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                builder: (_, _) => const DiscoverScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => StudentProfileScreen(
                      id: state.pathParameters['id']!,
                      preview: switch (state.extra) { final ProfilePreview preview => preview, _ => null },
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/chats',
                builder: (_, _) => const ChatsScreen(),
                routes: [
                  GoRoute(
                    path: 'new-group',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const CreateGroupScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => ChatScreen(conversationId: state.pathParameters['id']!),
                    routes: [
                      GoRoute(
                        path: 'sessions',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => ConversationSessionsScreen(conversationId: state.pathParameters['id']!),
                        routes: [
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (_, state) => SessionFormScreen(conversationId: state.pathParameters['id']!),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'group',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => GroupInfoScreen(groupId: state.pathParameters['id']!),
                        routes: [
                          GoRoute(
                            path: 'add',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (_, state) => AddMembersScreen(groupId: state.pathParameters['id']!),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plan',
                builder: (_, _) => const PlanScreen(),
                routes: [
                  GoRoute(
                    path: 'session/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => SessionDetailScreen(
                      sessionId: state.pathParameters['id']!,
                      preview: switch (state.extra) { final StudySession session => session, _ => null },
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => SessionFormScreen(sessionId: state.pathParameters['id']!),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/study',
                builder: (_, _) => const StudyPlansScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const PlanFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, state) => StudyPlanScreen(
                      planId: state.pathParameters['id']!,
                      preview: switch (state.extra) { final StudyPlan plan => plan, _ => null },
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => PlanFormScreen(planId: state.pathParameters['id']!),
                      ),
                      GoRoute(
                        path: 'topics/:topicId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, state) => TopicScreen(
                          planId: state.pathParameters['id']!,
                          topicId: state.pathParameters['topicId']!,
                        ),
                        routes: [
                          GoRoute(
                            path: 'practice',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (_, state) => PracticeScreen(
                              planId: state.pathParameters['id']!,
                              topicId: state.pathParameters['topicId']!,
                            ),
                          ),
                          GoRoute(
                            path: 'questions/new',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (_, state) => QuestionFormScreen(
                              planId: state.pathParameters['id']!,
                              topicId: state.pathParameters['topicId']!,
                            ),
                          ),
                          GoRoute(
                            path: 'questions/:questionId/edit',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (_, state) => QuestionFormScreen(
                              planId: state.pathParameters['id']!,
                              topicId: state.pathParameters['topicId']!,
                              questionId: state.pathParameters['questionId']!,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (_, _) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const EditProfileScreen(),
                  ),
                  GoRoute(
                    path: 'connections',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const ConnectionsScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (_, _) => const SettingsScreen(),
                    routes: [
                      GoRoute(
                        path: 'blocked',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, _) => const BlockedUsersScreen(),
                      ),
                      GoRoute(
                        path: 'account',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (_, _) => const LeaveAccountScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
