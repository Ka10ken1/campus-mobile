import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_client.dart';
import 'auth/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(tokenStorageProvider)));

/// Rebuilds the calling provider whenever one of [triggers] emits.
void invalidateWhen(Ref ref, Iterable<Stream<dynamic>> triggers) {
  final subscriptions = [for (final trigger in triggers) trigger.listen((_) => ref.invalidateSelf())];

  ref.onDispose(() {
    for (final subscription in subscriptions) {
      subscription.cancel();
    }
  });
}
