import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import 'models.dart';
import 'service_tier_repository.dart';

final serviceTierRepositoryProvider = Provider<ServiceTierRepository>(
  (ref) => ServiceTierRepository(ref.watch(apiClientProvider)),
);

/// The signed-in user's service tier; null when signed out.
/// Reloads when an admin changes the user's tier and after the live connection comes back.
final serviceTierProvider = FutureProvider<ServiceTierInfo?>((ref) async {
  final userId = ref.watch(sessionProvider.select((session) => session.value?.id));

  if (userId == null) return null;

  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.serviceTierChanged, realtime.resynced]);

  return ref.watch(serviceTierRepositoryProvider).getCurrent();
});
