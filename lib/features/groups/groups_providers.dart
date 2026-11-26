import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../chat/chat_providers.dart';
import 'data/groups_repository.dart';
import 'data/models.dart';

final groupsRepositoryProvider = Provider<GroupsRepository>((ref) => GroupsRepository(ref.watch(apiClientProvider)));

final groupProvider = FutureProvider.autoDispose.family<GroupDetail, String>((ref, id) {
  final realtime = ref.watch(chatRealtimeProvider);

  invalidateWhen(ref, [realtime.groupChanged.where((changed) => changed == id), realtime.resynced]);

  return ref.watch(groupsRepositoryProvider).get(id);
});
