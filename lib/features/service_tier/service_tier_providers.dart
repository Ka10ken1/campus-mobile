import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import 'data/models.dart';
import 'data/service_tier_repository.dart';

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

/// The user's upload limit in bytes, or null if it can't be loaded; the API checks the size again either way.
Future<int?> readUploadMaxBytes(WidgetRef ref) async {
  try {
    return (await ref.read(serviceTierProvider.future))?.uploadMaxBytes;
  } catch (_) {
    return null;
  }
}
