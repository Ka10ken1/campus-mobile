import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import '../discover/discover_providers.dart';
import 'data/connections_repository.dart';
import 'data/models.dart';

final connectionsRepositoryProvider = Provider<ConnectionsRepository>(
  (ref) => ConnectionsRepository(ref.watch(apiClientProvider)),
);

final incomingRequestsProvider = FutureProvider<List<ConnectionRequest>>((ref) {
  final userId = ref.watch(sessionProvider.select((session) => session.value?.id));

  if (userId == null) return [];

  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.connectionRequestReceived, realtime.connectionChanged, realtime.resynced]);

  return ref.watch(connectionsRepositoryProvider).getIncomingRequests();
});

final incomingRequestCountProvider = Provider<int>(
  (ref) => ref.watch(incomingRequestsProvider).value?.length ?? 0,
);

final sentRequestsProvider = FutureProvider.autoDispose<List<ConnectionRequest>>((ref) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.connectionRequestAccepted, realtime.connectionChanged, realtime.resynced]);

  return ref.watch(connectionsRepositoryProvider).getSentRequests();
});

final connectionsProvider = FutureProvider<List<Connection>>((ref) {
  final userId = ref.watch(sessionProvider.select((session) => session.value?.id));

  if (userId == null) return [];

  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.connectionRequestAccepted, realtime.connectionChanged, realtime.resynced]);

  return ref.watch(connectionsRepositoryProvider).getConnections();
});

final connectedUserIdsProvider = Provider<Set<String>>(
  (ref) => {for (final connection in ref.watch(connectionsProvider).value ?? <Connection>[]) connection.userId},
);

void refreshConnections(WidgetRef ref, {String? profileId}) {
  ref.invalidate(incomingRequestsProvider);
  ref.invalidate(sentRequestsProvider);
  ref.invalidate(connectionsProvider);

  if (profileId != null) ref.invalidate(studentProfileProvider(profileId));
}
