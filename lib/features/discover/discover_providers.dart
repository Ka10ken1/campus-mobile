import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'discover_repository.dart';
import 'models.dart';

final discoverRepositoryProvider = Provider<DiscoverRepository>(
  (ref) => DiscoverRepository(ref.watch(apiClientProvider)),
);

final universitiesProvider = FutureProvider.autoDispose<List<UniversityOption>>(
  (ref) => ref.watch(discoverRepositoryProvider).getUniversities(),
);

final studentProfileProvider = FutureProvider.autoDispose.family<StudentProfile, String>(
  (ref, id) => ref.watch(discoverRepositoryProvider).getProfile(id),
);
