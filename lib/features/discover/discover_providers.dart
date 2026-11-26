import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../chat/chat_providers.dart';
import 'data/discover_repository.dart';
import 'data/models.dart';

final discoverRepositoryProvider = Provider<DiscoverRepository>(
  (ref) => DiscoverRepository(ref.watch(apiClientProvider)),
);

final universitiesProvider = FutureProvider.autoDispose<List<UniversityOption>>(
  (ref) => ref.watch(discoverRepositoryProvider).getUniversities(),
);

final studentProfileProvider = FutureProvider.autoDispose.family<StudentProfile, String>((ref, id) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [
    realtime.connectionRequestReceived.where((event) => event.userId == id),
    realtime.connectionRequestAccepted.where((event) => event.userId == id),
    realtime.connectionChanged.where((userId) => userId == id),
    realtime.resynced,
  ]);

  return ref.watch(discoverRepositoryProvider).getProfile(id);
});
