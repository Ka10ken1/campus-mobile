import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../features/notifications/push_providers.dart';
import 'router.dart';

class CampusApp extends ConsumerWidget {
  const CampusApp({super.key});

  // Built once: building it runs the font lookups for every text style.
  static final _theme = buildAppTheme();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(pushCoordinatorProvider);

    return MaterialApp.router(
      title: 'Campus',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
