import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../chat/time_format.dart';
import 'connections_providers.dart';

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

class ConnectionsScreen extends ConsumerWidget {
  const ConnectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(incomingRequestCountProvider);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final connected = ref.watch(connectionsProvider).value?.length;
    final sent = ref.watch(sentRequestsProvider).value?.length;

    Widget count(int? value) =>
        value == null ? const SizedBox.shrink() : Text(' $value', style: const TextStyle(fontWeight: FontWeight.w500));

    return DefaultTabController(
      length: 3,
      initialIndex: pending > 0 ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(title: const Text('Connections')),
        body: Column(
          children: [
            Container(
              margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: scheme.outlineVariant, borderRadius: BorderRadius.circular(18)),
              child: TabBar(
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 4, offset: const Offset(0, 1))],
                ),
                labelColor: AppColors.ink,
                unselectedLabelColor: scheme.onSurfaceVariant,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                splashBorderRadius: BorderRadius.circular(14),
                tabs: [
                  Tab(
                    height: 42,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('Connected'), count(connected)]),
                  ),
                  Tab(
                    height: 42,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Received'),
                        if (pending > 0) ...[
                          const SizedBox(width: 6),
                          Badge(label: Text('$pending'), backgroundColor: scheme.primary),
                        ],
                      ],
                    ),
                  ),
                  Tab(
                    height: 42,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [const Text('Sent'), count(sent)]),
                  ),
                ],
              ),
            ),
            const Expanded(child: TabBarView(children: [_ConnectedTab(), _ReceivedTab(), _SentTab()])),
          ],
        ),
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

        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            leading: UserAvatar(name: connection.displayName, url: connection.avatarUrl, radius: 26),
            title: Text(connection.displayName, style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text('Connected ${formatChatListTime(connection.connectedAt)}'),
            onTap: () => context.push('/discover/${connection.userId}'),
            trailing: PopupMenuButton<void>(
              itemBuilder: (_) => [
                menuItem(
                  icon: Icons.person_remove_outlined,
                  label: 'Remove connection',
                  destructive: true,
                  onTap: () => _remove(context, ref, connection.userId, connection.displayName),
                ),
              ],
            ),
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

        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/discover/${request.userId}'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      UserAvatar(name: request.displayName, url: request.avatarUrl, radius: 26),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(request.displayName, style: Theme.of(context).textTheme.titleMedium),
                            Text(
                              'Wants to connect · ${formatChatListTime(request.createdAt)}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _run(context, ref, () => repository.accept(request.id)),
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                          child: const Text('Accept'),
                        ),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _run(context, ref, () => repository.decline(request.id)),
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                          child: const Text('Decline'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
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

        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            leading: UserAvatar(name: request.displayName, url: request.avatarUrl, radius: 26),
            title: Text(request.displayName, style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text('Requested ${formatChatListTime(request.createdAt)}'),
            onTap: () => context.push('/discover/${request.userId}'),
            trailing: TextButton(
              onPressed: () => _run(context, ref, () => repository.cancel(request.id)),
              child: const Text('Cancel'),
            ),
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
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              itemCount: itemCount(items),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => itemBuilder(context, items, index),
            ),
    );
  }
}
