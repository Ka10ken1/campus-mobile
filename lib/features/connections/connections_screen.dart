import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import 'connections_providers.dart';

class ConnectionsButton extends ConsumerWidget {
  const ConnectionsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(incomingRequestCountProvider);

    return IconButton(
      tooltip: 'Connections',
      onPressed: () => context.push('/profile/connections'),
      icon: Badge(isLabelVisible: pending > 0, label: Text('$pending'), child: const Icon(Icons.people_outline)),
    );
  }
}

class ConnectionsScreen extends ConsumerWidget {
  const ConnectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(incomingRequestCountProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Connections'),
          bottom: TabBar(
            tabs: [
              const Tab(text: 'Connected'),
              Tab(
                child: Badge(
                  isLabelVisible: pending > 0,
                  label: Text('$pending'),
                  offset: const Offset(12, -6),
                  child: const Text('Received'),
                ),
              ),
              const Tab(text: 'Sent'),
            ],
          ),
        ),
        body: const TabBarView(children: [_ConnectedTab(), _ReceivedTab(), _SentTab()]),
      ),
    );
  }
}

Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);

  try {
    await action();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
  } finally {
    refreshConnections(ref);
  }
}

class _ConnectedTab extends ConsumerWidget {
  const _ConnectedTab();

  Future<void> _remove(BuildContext context, WidgetRef ref, String userId, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove $name?'),
        content: const Text('You\'ll no longer be connected. You can send a new request later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    await _run(context, ref, () => ref.read(connectionsRepositoryProvider).removeConnection(userId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncList(
      value: ref.watch(connectionsProvider),
      onRetry: () => ref.invalidate(connectionsProvider),
      emptyMessage: 'No connections yet. Send a request from someone\'s profile in Discover.',
      itemCount: (connections) => connections.length,
      itemBuilder: (context, connections, index) {
        final connection = connections[index];

        return ListTile(
          leading: UserAvatar(name: connection.displayName, url: connection.avatarUrl),
          title: Text(connection.displayName),
          onTap: () => context.push('/discover/${connection.userId}'),
          trailing: PopupMenuButton<void>(
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => _remove(context, ref, connection.userId, connection.displayName),
                child: const Text('Remove connection'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ReceivedTab extends ConsumerWidget {
  const _ReceivedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(connectionsRepositoryProvider);

    return _AsyncList(
      value: ref.watch(incomingRequestsProvider),
      onRetry: () => ref.invalidate(incomingRequestsProvider),
      emptyMessage: 'No pending requests.',
      itemCount: (requests) => requests.length,
      itemBuilder: (context, requests, index) {
        final request = requests[index];

        return ListTile(
          leading: UserAvatar(name: request.displayName, url: request.avatarUrl),
          title: Text(request.displayName),
          onTap: () => context.push('/discover/${request.userId}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Decline',
                icon: const Icon(Icons.close),
                onPressed: () => _run(context, ref, () => repository.decline(request.id)),
              ),
              IconButton.filled(
                tooltip: 'Accept',
                icon: const Icon(Icons.check),
                onPressed: () => _run(context, ref, () => repository.accept(request.id)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SentTab extends ConsumerWidget {
  const _SentTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(connectionsRepositoryProvider);

    return _AsyncList(
      value: ref.watch(sentRequestsProvider),
      onRetry: () => ref.invalidate(sentRequestsProvider),
      emptyMessage: 'You haven\'t sent any pending requests.',
      itemCount: (requests) => requests.length,
      itemBuilder: (context, requests, index) {
        final request = requests[index];

        return ListTile(
          leading: UserAvatar(name: request.displayName, url: request.avatarUrl),
          title: Text(request.displayName),
          onTap: () => context.push('/discover/${request.userId}'),
          trailing: TextButton(
            onPressed: () => _run(context, ref, () => repository.cancel(request.id)),
            child: const Text('Cancel'),
          ),
        );
      },
    );
  }
}

class _AsyncList<T> extends StatelessWidget {
  const _AsyncList({
    required this.value,
    required this.onRetry,
    required this.emptyMessage,
    required this.itemCount,
    required this.itemBuilder,
  });

  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final String emptyMessage;
  final int Function(List<T>) itemCount;
  final Widget Function(BuildContext, List<T>, int) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(ApiException.from(e).message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Try again')),
            ],
          ),
        ),
      ),
      data: (items) => items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  emptyMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: itemCount(items),
              itemBuilder: (context, index) => itemBuilder(context, items, index),
            ),
    );
  }
}
