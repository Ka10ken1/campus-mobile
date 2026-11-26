import 'package:campus_mobile/core/network/api_client.dart';
import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/core/auth/token_storage.dart';
import 'package:campus_mobile/features/auth/session_controller.dart';
import 'package:campus_mobile/features/connections/connections_providers.dart';
import 'package:campus_mobile/features/connections/data/models.dart';
import 'package:campus_mobile/features/discover/discover_providers.dart';
import 'package:campus_mobile/features/discover/data/discover_repository.dart';
import 'package:campus_mobile/features/discover/widgets/map/map_view.dart';
import 'package:campus_mobile/features/discover/data/models.dart';
import 'package:campus_mobile/shared/models/enrollment.dart';
import 'package:campus_mobile/shared/models/user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _university(String id, String name, double longitude, int count, {bool inScope = true, double? distance}) => {
      'id': id,
      'name': name,
      'latitude': 41.7,
      'longitude': longitude,
      'distanceMeters': distance,
      'studentCount': count,
      'isInScope': inScope,
    };

final _mapJson = {
  'homeUniversityId': 'home',
  'nearbyRadiusMeters': 5000,
  'allUniversities': false,
  'universities': [
    _university('home', 'Tbilisi State University', 44.78, 2, distance: 0),
    _university('ilia', 'Ilia State University', 44.80, 5, distance: 2100),
    _university('caucasus', 'Caucasus University', 44.83, 3, inScope: false, distance: 7400),
  ],
};

StudentSummary _student(String id, String name) => StudentSummary.fromJson({
      'id': id,
      'displayName': name,
      'university': {'id': 'ilia', 'name': 'Ilia State University'},
      'fieldOfStudy': {'id': 'f1', 'name': 'Computer Science'},
      'degreeLevel': 'Master',
      'sharedInterests': <String>[],
    });

class _FakeDiscoverRepository extends DiscoverRepository {
  _FakeDiscoverRepository() : super(ApiClient(TokenStorage()));

  DiscoverFilters? listedWith;

  @override
  Future<DiscoveryMap> getMap(DiscoverFilters filters) async => DiscoveryMap.fromJson(_mapJson);

  @override
  Future<PagedResult<StudentSummary>> discover(DiscoverFilters filters, {required int page, required bool allUniversities}) async {
    listedWith = filters;

    return PagedResult(
      items: [_student('s1', 'Nino Gelashvili'), _student('s2', 'Giorgi Tsiklauri'), _student('s3', 'Mariam Lomidze'), _student('s4', 'Luka Beridze')],
      page: 1,
      hasMore: true,
    );
  }
}

class _FakeSession extends SessionController {
  @override
  Future<UserInfo?> build() async => const UserInfo(
        id: 'me',
        displayName: 'Ana',
        emailVerified: true,
        isStudent: true,
        interests: [],
        privacy: PrivacySettings(profileVisibility: Audience.everyone, messagePermission: Audience.everyone),
      );
}

Future<(_FakeDiscoverRepository, List<University>)> _pump(WidgetTester tester) async {
  final repository = _FakeDiscoverRepository();
  final seeAll = <University>[];
  SharedPreferences.setMockInitialValues({});

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        discoverRepositoryProvider.overrideWithValue(repository),
        sessionProvider.overrideWith(_FakeSession.new),
        connectionsProvider.overrideWith((ref) async => const <Connection>[]),
        sentRequestsProvider.overrideWith((ref) async => const <ConnectionRequest>[]),
        incomingRequestsProvider.overrideWith((ref) async => const <ConnectionRequest>[]),
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: DiscoverMapView(filters: const DiscoverFilters(), onSeeAll: seeAll.add)),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return (repository, seeAll);
}

void main() {
  test('DiscoveryMap parses the universities and finds the home one', () {
    final map = DiscoveryMap.fromJson(_mapJson);

    expect(map.home?.name, 'Tbilisi State University');
    expect(map.universities.where((x) => !x.isInScope).single.id, 'caucasus');
    expect(map.universities[1].distanceMeters, 2100);
  });

  testWidgets('The map pins each university and sums the students in range', (tester) async {
    await _pump(tester);

    expect(find.bySemanticsLabel('Tbilisi State University, your campus, 2 students'), findsOneWidget);
    expect(find.bySemanticsLabel('Ilia State University, 5 students'), findsOneWidget);
    expect(find.bySemanticsLabel('Caucasus University, outside your area, part of Pro'), findsOneWidget);
    expect(find.text('7 students within 5 km of your campus'), findsOneWidget);
    expect(find.text('© OpenStreetMap'), findsOneWidget);
  });

  testWidgets('A university in range lists its best matches and leads to the full list', (tester) async {
    final (repository, seeAll) = await _pump(tester);

    await tester.tap(find.bySemanticsLabel('Ilia State University, 5 students'));
    await tester.pumpAndSettle();

    expect(find.text('2.1 km from your campus · 5 students match'), findsOneWidget);
    expect(repository.listedWith?.university?.id, 'ilia');
    expect(find.text('Nino Gelashvili'), findsOneWidget);
    expect(find.text('Luka Beridze'), findsNothing);

    await tester.tap(find.text('See all 5 students'));
    await tester.pumpAndSettle();

    expect(seeAll.single.id, 'ilia');
  });

  testWidgets('A university out of range explains it is part of Pro', (tester) async {
    await _pump(tester);

    await tester.tap(find.bySemanticsLabel('Caucasus University, outside your area, part of Pro'));
    await tester.pumpAndSettle();

    expect(find.text('Other universities are part of Pro'), findsOneWidget);
    expect(find.text('3 students here match your filters'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('Other universities are part of Pro'), findsNothing);
  });

  testWidgets('The map opens on the street style and switches to terrain, remembering the choice', (tester) async {
    await _pump(tester);

    String tiles() => tester.widget<TileLayer>(find.byType(TileLayer)).urlTemplate!;

    expect(tiles(), contains('tile.openstreetmap.org'));
    expect(find.text('© OpenStreetMap'), findsOneWidget);

    await tester.tap(find.text('Terrain'));
    await tester.pumpAndSettle();

    expect(tiles(), contains('opentopomap.org'));
    expect(find.text('© OpenStreetMap, SRTM · OpenTopoMap'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('discover_map_style'), 'terrain');
  });
}
