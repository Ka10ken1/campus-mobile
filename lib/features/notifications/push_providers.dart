import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../app/router.dart';
import '../auth/session_controller.dart';
import 'data/push_service.dart';

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref.watch(apiClientProvider)));

/// Registers this device for notifications once the user is signed in and opens the screen a tapped notification is about.
final pushCoordinatorProvider = Provider<void>((ref) {
  final push = ref.watch(pushServiceProvider);
  final router = ref.watch(routerProvider);

  String? pendingRoute;

  void openPending() {
    final route = pendingRoute;

    if (route == null || ref.read(sessionProvider).value?.currentEnrollment == null) return;

    pendingRoute = null;
    router.go(route);
  }

  ref.listen(sessionProvider, (_, next) {
    if (next.value?.currentEnrollment == null) return;

    push.register();
    openPending();
  }, fireImmediately: true);

  final opened = push.opened.listen((data) {
    pendingRoute = routeForPush(data);
    openPending();
  });

  ref.onDispose(opened.cancel);

  push.launchedBy().then((data) {
    if (data == null) return;

    pendingRoute = routeForPush(data);
    openPending();
  });
});
