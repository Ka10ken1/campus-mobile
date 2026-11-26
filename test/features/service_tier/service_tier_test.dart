import 'package:campus_mobile/core/network/api_exception.dart';
import 'package:campus_mobile/core/theme.dart';
import 'package:campus_mobile/shared/widgets/picker_field.dart';
import 'package:campus_mobile/features/discover/discover_providers.dart';
import 'package:campus_mobile/features/discover/widgets/filter_sheet.dart';
import 'package:campus_mobile/features/discover/data/models.dart';
import 'package:campus_mobile/shared/models/enrollment.dart';
import 'package:campus_mobile/features/onboarding/onboarding_providers.dart';
import 'package:campus_mobile/features/service_tier/widgets/limit_dialog.dart';
import 'package:campus_mobile/features/service_tier/data/models.dart';
import 'package:dio/dio.dart';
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

  group('Limit message', () {
    const localizations = DefaultMaterialLocalizations();
    final now = DateTime(2026, 11, 20, 9, 0);

    ApiException limitError(String feature, {int? limit, DateTime? resetsAt}) => ApiException(
          message: 'You\'ve reached your service tier\'s limit for this feature.',
          errorCode: 'ServiceTierLimitReached',
          statusCode: 403,
          feature: feature,
          limit: limit,
          resetsAt: resetsAt,
        );

    (String, String) message(ApiException error, {String? tierName = 'Free'}) =>
        limitMessage(error, tierName: tierName, now: now, localizations: localizations, alwaysUse24HourFormat: true);

    test('connection requests say how many and when more can be sent today', () {
      final (title, body) = message(limitError(Features.dailyConnectionRequests, limit: 10, resetsAt: DateTime(2026, 11, 20, 14, 30)));

      expect(title, 'You\'ve sent 10 connection requests today');
      expect(body, 'That\'s the limit on Free. You can send more at 14:30.');
    });

    test('a reset after midnight says tomorrow', () {
      final (_, body) = message(limitError(Features.dailyConnectionRequests, limit: 10, resetsAt: DateTime(2026, 11, 21, 8, 5)));

      expect(body, 'That\'s the limit on Free. You can send more tomorrow at 08:05.');
    });

    test('uploads say the size limit', () {
      final (title, body) = message(limitError(Features.uploadMaxSize, limit: 10 * 1024 * 1024));

      expect(title, 'This file is too large');
      expect(body, 'On Free you can upload files up to 10.0 MB.');
    });

    test('AI requests say when they reset', () {
      final (title, body) = message(limitError(Features.monthlyAiHelperRequests, limit: 10, resetsAt: DateTime(2026, 12, 1)));

      expect(title, 'You\'ve used your 10 AI requests this month');
      expect(body, 'That\'s the limit on Free. They reset on ${localizations.formatMediumDate(DateTime(2026, 12, 1))}.');
    });

    test('a feature the tier does not include says so', () {
      final (title, _) = message(limitError(Features.monthlyAiHelperRequests, limit: 0));

      expect(title, 'Not included in Free');
    });

    test('an unknown feature falls back to the API message, and an unknown tier is named generically', () {
      final (title, body) = message(limitError('SomethingNew', limit: 3), tierName: null);

      expect(title, 'You\'ve reached a limit');
      expect(body, 'You\'ve reached your service tier\'s limit for this feature.');
      expect(message(limitError(Features.activeStudyPlans, limit: 1), tierName: null).$2, contains('your service tier'));
    });
  });

  test('ApiException reads the limit details from the problem response', () {
    final error = ApiException.from(DioException(
      requestOptions: RequestOptions(path: '/users/1/connection-requests'),
      response: Response(
        requestOptions: RequestOptions(path: '/users/1/connection-requests'),
        statusCode: 403,
        data: {
          'detail': 'You\'ve reached your service tier\'s limit for this feature.',
          'errorCode': 'ServiceTierLimitReached',
          'feature': 'DailyConnectionRequests',
          'limit': 10,
          'resetsAt': '2026-11-21T09:14:00Z',
        },
      ),
    ));

    expect(error.isServiceTierLimit, isTrue);
    expect(error.feature, Features.dailyConnectionRequests);
    expect(error.limit, 10);
    expect(error.resetsAt, DateTime.utc(2026, 11, 21, 9, 14));
  });

  testWidgets('a limit error opens the dialog and any other error is left to the caller', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: SizedBox())),
      ),
    );

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));

    expect(showServiceTierLimit(navigator, ApiException(message: 'Nope', errorCode: 'Conflict')), isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);

    final shown = showServiceTierLimit(
      navigator,
      ApiException(message: 'Too large', errorCode: 'ServiceTierLimitReached', feature: Features.uploadMaxSize, limit: 1024 * 1024),
    );
    await tester.pumpAndSettle();

    expect(shown, isTrue);
    expect(find.text('This file is too large'), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  group('Upload limit', () {
    ServiceTierInfo tier({required bool isEnabled, int? limit}) => ServiceTierInfo(
          id: 'Free',
          name: 'Free',
          features: {
            Features.uploadMaxSize: FeatureAllowance(
              feature: Features.uploadMaxSize,
              name: 'Upload size',
              kind: 'MaxSize',
              period: 'None',
              isEnabled: isEnabled,
              limit: limit,
            ),
          },
        );

    test('is the tier limit in bytes', () {
      expect(tier(isEnabled: true, limit: 10 * 1024 * 1024).uploadMaxBytes, 10 * 1024 * 1024);
    });

    test('is null when the tier sets no limit or the feature is missing', () {
      expect(tier(isEnabled: true).uploadMaxBytes, isNull);
      expect(const ServiceTierInfo(id: 'Pro', name: 'Pro', features: {}).uploadMaxBytes, isNull);
    });

    test('is zero when uploads are switched off for the tier', () {
      expect(tier(isEnabled: false, limit: 10).uploadMaxBytes, 0);
    });
  });

  testWidgets('a picked file over the limit explains the limit before uploading', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: SizedBox())),
      ),
    );

    showUploadTooLarge(tester.state<NavigatorState>(find.byType(Navigator)), 10 * 1024 * 1024);
    await tester.pumpAndSettle();

    expect(find.text('This file is too large'), findsOneWidget);
    expect(find.textContaining('up to 10.0 MB'), findsOneWidget);
  });
}
