import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../shared/models/enrollment.dart';
import 'data/models.dart';
import 'data/onboarding_repository.dart';

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) => OnboardingRepository(ref.watch(apiClientProvider)),
);

final universityEmailsProvider = FutureProvider.autoDispose<List<UniversityEmail>>(
  (ref) => ref.watch(onboardingRepositoryProvider).getUniversityEmails(),
);

final fieldsOfStudyProvider = FutureProvider.autoDispose<List<FieldOfStudy>>(
  (ref) => ref.watch(onboardingRepositoryProvider).getFieldsOfStudy(),
);
