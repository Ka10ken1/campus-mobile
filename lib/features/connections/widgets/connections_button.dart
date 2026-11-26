import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../connections_providers.dart';

class ConnectionsButton extends ConsumerWidget {
  const ConnectionsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(incomingRequestCountProvider);

    return IconButton(
      tooltip: 'Connections',
      onPressed: () => context.push('/profile/connections'),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        fixedSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      icon: Badge(
        isLabelVisible: pending > 0,
        label: Text('$pending'),
        child: const Icon(Icons.people_outline),
      ),
    );
  }
}
