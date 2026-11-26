import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../chat_providers.dart';

/// A slim notice shown while the live chat connection is down, so users know new messages
/// may be delayed. Takes no space when everything is fine.
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(chatRealtimeProvider).offline;
    final scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<bool>(
      valueListenable: offline,
      builder: (context, isOffline, _) {
        if (!isOffline) return const SizedBox.shrink();

        return Semantics(
          liveRegion: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            color: scheme.secondaryContainer,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: scheme.onSecondaryContainer),
                ),
                const SizedBox(width: 10),
                Text(
                  'Reconnecting… new messages may be delayed',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSecondaryContainer),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
