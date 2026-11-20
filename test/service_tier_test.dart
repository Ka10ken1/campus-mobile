import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/core/widgets/picker_field.dart';
import 'package:campus_mobile/features/discover/discover_providers.dart';
import 'package:campus_mobile/features/discover/filter_sheet.dart';
import 'package:campus_mobile/features/discover/models.dart';
import 'package:campus_mobile/features/onboarding/models.dart';
import 'package:campus_mobile/features/onboarding/onboarding_providers.dart';
import 'package:campus_mobile/features/service_tier/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ServiceTierInfo parses the free tier with usage', () {
    final tier = ServiceTierInfo.fromJson({
      'id': 'Free',
      'name': 'Free',
      'source': null,
      'endsAt': null,
      'features': [
        {
          'feature': 'CrossUniversityDiscovery',
          'name': 'Cross-university discovery',
          'kind': 'Toggle',
          'period': 'None',
          'isEnabled': false,
          'limit': null,
          'used': null,
          'resetsAt': null,
        },
        {
          'feature': 'DailyConnectionRequests',
          'name': 'Connection requests',
          'kind': 'Quota',
          'period': 'Rolling24Hours',
          'isEnabled': true,
          'limit': 10,
          'used': 3,
          'resetsAt': '2026-11-21T09:14:00Z',
        },
      ],
    });

    expect(tier.isFree, isTrue);
    expect(tier.isEnabled(Features.crossUniversityDiscovery), isFalse);
    expect(tier.isEnabled(Features.dailyConnectionRequests), isTrue);
    expect(tier.features[Features.dailyConnectionRequests]!.used, 3);
    expect(tier.features[Features.dailyConnectionRequests]!.resetsAt, DateTime.utc(2026, 11, 21, 9, 14));
  });

  test('ServiceTierInfo parses pro with an end date, and a missing feature counts as off', () {
    final tier = ServiceTierInfo.fromJson({
      'id': 'Pro',
      'name': 'Pro',
      'source': 'Admin',
      'endsAt': '2026-12-31T00:00:00Z',
      'features': <dynamic>[],
    });

    expect(tier.isFree, isFalse);
    expect(tier.source, 'Admin');
    expect(tier.endsAt, DateTime.utc(2026, 12, 31));
    expect(tier.isEnabled(Features.crossUniversityDiscovery), isFalse);
  });

  group('Filter sheet', () {
    const mine = University(id: 'u1', name: 'Tbilisi State University');

    Future<void> pump(WidgetTester tester, {required bool allUniversities}) {
      return tester.pumpWidget(
        ProviderScope(
          overrides: [
            universitiesProvider.overrideWith((ref) async => const [
                  UniversityOption(id: 'u1', name: 'Tbilisi State University', city: 'Tbilisi', country: 'Georgia'),
                  UniversityOption(id: 'u2', name: 'Kutaisi International University', city: 'Kutaisi', country: 'Georgia'),
                ]),
            fieldsOfStudyProvider.overrideWith((ref) async => const <FieldOfStudy>[]),
          ],
          child: MaterialApp(
            theme: buildAppTheme(),
            home: Scaffold(
              body: FilterSheet(initial: const DiscoverFilters(), allUniversities: allUniversities, myUniversity: mine),
            ),
          ),
        ),
      );
    }

    testWidgets('offers only the own university on free and says the rest is part of pro', (tester) async {
      await pump(tester, allUniversities: false);
      await tester.pumpAndSettle();

      expect(find.text('Finding students at other universities is part of Pro.'), findsOneWidget);

      await tester.tap(find.byType(PickerField<University>));
      await tester.pumpAndSettle();

      expect(find.text('Tbilisi State University'), findsOneWidget);
      expect(find.text('Kutaisi International University'), findsNothing);
    });

    testWidgets('offers every university on pro', (tester) async {
      await pump(tester, allUniversities: true);
      await tester.pumpAndSettle();

      expect(find.text('Finding students at other universities is part of Pro.'), findsNothing);

      await tester.tap(find.byType(PickerField<University>));
      await tester.pumpAndSettle();

      expect(find.text('Tbilisi State University'), findsOneWidget);
      expect(find.text('Kutaisi International University'), findsOneWidget);
    });
  });
}
