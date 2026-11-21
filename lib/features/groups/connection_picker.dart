import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import '../connections/connections_providers.dart';

class ConnectionPicker extends ConsumerWidget {
  const ConnectionPicker({
    super.key,
    required this.selected,
    required this.onToggle,
    this.exclude = const {},
    this.maxSelected,
  });

  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final Set<String> exclude;
  final int? maxSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final connections = ref.watch(connectionsProvider);

    return connections.when(
      loading: () => const Skeleton(
        child: Column(children: [SkeletonListTile(), SkeletonListTile(titleWidth: 0.4), SkeletonListTile(titleWidth: 0.62)]),
      ),
      error: (e, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(ApiException.from(e).message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => ref.invalidate(connectionsProvider), child: const Text('Try again')),
          ],
        ),
      ),
      data: (all) {
        final available = all.where((x) => !exclude.contains(x.userId)).toList();

        if (available.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isEmpty
                  ? 'You can only add people you\'re connected with. Send some connection requests from Discover first.'
                  : 'Everyone you\'re connected with is already in this group.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          );
        }

        final full = maxSelected != null && selected.length >= maxSelected!;

        return Column(
          children: [
            for (final connection in available)
              CheckboxListTile(
                value: selected.contains(connection.userId),
                onChanged: full && !selected.contains(connection.userId) ? null : (_) => onToggle(connection.userId),
                controlAffinity: ListTileControlAffinity.trailing,
                secondary: UserAvatar(name: connection.displayName, url: connection.avatarUrl),
                title: Text(connection.displayName),
              ),
          ],
        );
      },
    );
  }
}
