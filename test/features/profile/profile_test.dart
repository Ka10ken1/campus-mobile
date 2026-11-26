import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/features/auth/session_controller.dart';
import 'package:campus_mobile/features/chat/chat_providers.dart';
import 'package:campus_mobile/features/chat/data/models.dart';
import 'package:campus_mobile/features/connections/connections_providers.dart';
import 'package:campus_mobile/features/connections/data/models.dart';
import 'package:campus_mobile/shared/models/enrollment.dart';
import 'package:campus_mobile/features/profile/data/study_progress.dart';
import 'package:campus_mobile/features/profile/screens/profile_screen.dart';
import 'package:campus_mobile/features/profile/screens/settings_screen.dart';
import 'package:campus_mobile/shared/models/user.dart';
import 'package:campus_mobile/features/service_tier/data/models.dart';
import 'package:campus_mobile/features/service_tier/service_tier_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Enrollment _enrollment({int startYear = 2024, int? graduation = 2026}) => Enrollment(
      id: 'e1',
      university: const University(id: 'u1', name: 'Tbilisi State University'),
      fieldOfStudy: const FieldOfStudy(id: 'f1', name: 'Computer Science'),
      degreeLevel: DegreeLevel.master,
      startYear: startYear,
      expectedGraduationYear: graduation,
    );

UserInfo _user({bool complete = false}) => UserInfo(
      id: 'me',
      displayName: 'Ana Kapanadze',
      email: 'ana@example.com',
      emailVerified: true,
      isStudent: true,
      privacy: const PrivacySettings(profileVisibility: Audience.sameUniversity, messagePermission: Audience.everyone),
      currentEnrollment: _enrollment(),
      avatarUrl: complete ? 'https://cdn.example.com/a.jpg' : null,
      bio: complete ? 'Working on NLP.' : null,
      interests: complete ? const ['Chess'] : const [],
      canTeach: complete ? const ['Python'] : const [],
      wantsToLearn: complete ? const ['Go'] : const [],
    );

UserInfo _signedIn = _user();

class _FakeSession extends SessionController {
  @override
  Future<UserInfo?> build() async => _signedIn;
}

class _NoConversations extends ConversationsController {
  @override
  Future<List<Conversation>> build() async => [];
}

Future<void> _pump(WidgetTester tester, Widget screen, {ServiceTierInfo? tier}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(_FakeSession.new),
        conversationsProvider.overrideWith(_NoConversations.new),
        connectionsProvider.overrideWith((ref) async => const <Connection>[]),
        incomingRequestCountProvider.overrideWithValue(2),
        blockedUsersProvider.overrideWith((ref) async => const []),
        serviceTierProvider.overrideWith((ref) async => tier),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('StudyProgress', () {
    test('counts academic years from September and fills the bar up to graduation', () {
      final progress = StudyProgress.of(_enrollment(), DateTime(2025, 11, 21))!;

      expect(progress.year, 2);
      expect(progress.years, 2);
      expect(progress.fraction, closeTo(0.67, 0.02));
    });

    test('stays within the degree before it starts and after graduation', () {
      final before = StudyProgress.of(_enrollment(), DateTime(2024, 6))!;
      final after = StudyProgress.of(_enrollment(), DateTime(2027, 3))!;

      expect((before.year, before.fraction), (1, 0.0));
      expect((after.year, after.fraction), (2, 1.0));
    });

    test('has nothing to show without a later graduation year', () {
      expect(StudyProgress.of(_enrollment(graduation: null), DateTime(2025)), isNull);
      expect(StudyProgress.of(_enrollment(startYear: 2026, graduation: 2026), DateTime(2025)), isNull);
    });
  });

  test('profileChecklist counts verified studies as done and the rest as to do', () {
    final open = profileChecklist(_user());
    final full = profileChecklist(_user(complete: true));

    expect(open.where((item) => item.done).map((item) => item.label), ['Verify your university email', 'Add your studies']);
    expect(full.every((item) => item.done), isTrue);
  });

  testWidgets('An incomplete profile shows the student card and what is left to add', (tester) async {
    _signedIn = _user();
    await _pump(tester, const ProfileScreen());

    expect(find.text('Ana Kapanadze'), findsOneWidget);
    expect(find.text('Master · Computer Science'), findsOneWidget);
    expect(find.text('Finish your profile'), findsOneWidget);
    expect(find.text('2 of 7'), findsOneWidget);
    expect(find.text('New requests'), findsOneWidget);
    expect(find.text('Skill swap'.toUpperCase()), findsNothing);
  });

  testWidgets('A complete profile drops the checklist and shows about and skills', (tester) async {
    _signedIn = _user(complete: true);
    await _pump(tester, const ProfileScreen());

    expect(find.text('Finish your profile'), findsNothing);
    await tester.scrollUntilVisible(find.text('I want to learn'), 200);
    expect(find.text('Working on NLP.'), findsOneWidget);
    expect(find.text('I can teach'), findsOneWidget);
    expect(find.text('Python'), findsOneWidget);
  });

  testWidgets('Settings shows the plan and explains each privacy choice in a sheet', (tester) async {
    _signedIn = _user();
    await _pump(
      tester,
      const SettingsScreen(),
      tier: ServiceTierInfo.fromJson({
        'id': 'Free',
        'name': 'Free',
        'features': [
          {
            'feature': 'DailyConnectionRequests',
            'name': 'Connection requests',
            'kind': 'Quota',
            'period': 'Rolling24Hours',
            'isEnabled': true,
            'limit': 10,
            'used': 4,
          },
          {
            'feature': 'CrossUniversityDiscovery',
            'name': 'Cross-university discovery',
            'kind': 'Toggle',
            'period': 'None',
            'isEnabled': false,
          },
        ],
      }),
    );

    expect(find.text('4 of 10'), findsOneWidget);
    expect(find.text('Not included'), findsOneWidget);
    expect(find.text('My university'), findsOneWidget);

    await tester.tap(find.text('Who can see my profile'));
    await tester.pumpAndSettle();

    expect(find.text('Only students at Tbilisi State University.'), findsOneWidget);
    expect(find.text('Saved as soon as you choose'), findsOneWidget);

    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Deactivate or delete account'), 200);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
