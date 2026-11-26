import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/time_format.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/status_view.dart';
import '../../chat/chat_providers.dart';
import '../../chat/data/chat_repository.dart';
import '../../discover/data/models.dart' show ProfilePreview;
import '../../service_tier/widgets/limit_dialog.dart';
import '../connections_providers.dart';
import '../data/models.dart';

/// Runs [action], showing its failure as a snackbar, and refreshes the connection lists either way.
/// Returns whether it succeeded.
Future<bool> _run(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);

  try {
    await action();

    return true;
  } catch (e) {
    if (!showServiceTierLimit(navigator, e)) messenger.showError(e);

    return false;
  } finally {
    refreshConnections(ref);
  }
}

/// Opens (or starts) the chat with [userId]. Takes its dependencies up front so it
/// still works from a snackbar action after the screen has gone.
Future<void> _openChat(ChatRepository chat, GoRouter router, ScaffoldMessengerState messenger, String userId) async {
  try {
    final conversation = await chat.startConversation(userId);

    router.push('/chats/${conversation.id}');
  } catch (e) {
    messenger.showError(e);
  }
}

class ConnectedTab extends ConsumerWidget {
  const ConnectedTab({super.key});

  Future<void> _remove(BuildContext context, WidgetRef ref, String userId, String name) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Remove $name?',
      message: 'You\'ll no longer be connected. You can send a new request later.',
      confirmLabel: 'Remove',
    );

    if (!confirmed || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);

    if (await _run(context, ref, () => ref.read(connectionsRepositoryProvider).removeConnection(userId))) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('Removed $name')));
    }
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

        void message() => _openChat(
              ref.read(chatRepositoryProvider),
              GoRouter.of(context),
              ScaffoldMessenger.of(context),
              connection.userId,
            );

        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
            leading: UserAvatar(name: connection.displayName, url: connection.avatarUrl, radius: 26),
            title: Text(connection.displayName, style: Theme.of(context).textTheme.titleMedium),
            subtitle: Text('Connected ${formatChatListTime(connection.connectedAt)}'),
            onTap: () => context.push(
              '/discover/${connection.userId}',
              extra: ProfilePreview(displayName: connection.displayName, avatarUrl: connection.avatarUrl),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Message ${connection.displayName}',
                  onPressed: message,
                  icon: const Icon(Icons.chat_bubble_outline),
                ),
                PopupMenuButton<void>(
                  tooltip: 'More options for ${connection.displayName}',
                  itemBuilder: (_) => [
                    menuItem(icon: Icons.chat_bubble_outline, label: 'Message', onTap: message),
                    menuItem(
                      icon: Icons.person_remove_outlined,
                      label: 'Remove connection',
                      destructive: true,
                      onTap: () => _remove(context, ref, connection.userId, connection.displayName),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class ReceivedTab extends ConsumerWidget {
  const ReceivedTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(connectionsRepositoryProvider);

    Future<void> accept(ConnectionRequest request) async {
      final messenger = ScaffoldMessenger.of(context);
      final router = GoRouter.of(context);
      final chat = ref.read(chatRepositoryProvider);

      if (!await _run(context, ref, () => repository.accept(request.id))) return;

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('You\'re now connected with ${request.displayName}'),
            action: SnackBarAction(
              label: 'Message',
              onPressed: () => _openChat(chat, router, messenger, request.userId),
            ),
          ),
        );
    }

    Future<void> decline(ConnectionRequest request) async {
      final messenger = ScaffoldMessenger.of(context);
      final container = ProviderScope.containerOf(context);

      if (!await _run(context, ref, () => repository.decline(request.id))) return;

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Declined ${request.displayName}'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  await repository.restore(request.id);
                } catch (e) {
                  messenger.showError(e);
                }

                container
                  ..invalidate(incomingRequestsProvider)
                  ..invalidate(sentRequestsProvider)
                  ..invalidate(connectionsProvider);
              },
            ),
          ),
        );
    }

    return _AsyncList(
      value: ref.watch(incomingRequestsProvider),
      onRetry: () => ref.invalidate(incomingRequestsProvider),
      emptyMessage: 'No pending requests.',
      itemCount: (requests) => requests.length,
      itemBuilder: (context, requests, index) {
        final request = requests[index];

        return _ReceivedCard(
          key: ValueKey(request.id),
          request: request,
          onAccept: () => accept(request),
          onDecline: () => decline(request),
        );
      },
    );
  }
}

/// A received request. Tracks its own busy state so a double tap can't answer it twice.
class _ReceivedCard extends StatefulWidget {
  const _ReceivedCard({super.key, required this.request, required this.onAccept, required this.onDecline});

  final ConnectionRequest request;
  final Future<void> Function() onAccept;
  final Future<void> Function() onDecline;

  @override
  State<_ReceivedCard> createState() => _ReceivedCardState();
}

class _ReceivedCardState extends State<_ReceivedCard> {
  bool _accepting = false;
  bool _declining = false;

  bool get _busy => _accepting || _declining;

  Future<void> _answer(Future<void> Function() action, {required bool accepting}) async {
    if (_busy) return;

    setState(() => accepting ? _accepting = true : _declining = true);

    try {
      await action();
    } finally {
      if (mounted) {
        setState(() {
          _accepting = false;
          _declining = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final theme = Theme.of(context);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          '/discover/${request.userId}',
          extra: ProfilePreview(displayName: request.displayName, avatarUrl: request.avatarUrl),
        ),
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
                        Text(request.displayName, style: theme.textTheme.titleMedium),
                        Text(
                          'Wants to connect · ${formatChatListTime(request.createdAt)}',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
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
                      onPressed: _busy ? null : () => _answer(widget.onAccept, accepting: true),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                      child: _accepting ? const ButtonSpinner() : const Text('Accept'),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _answer(widget.onDecline, accepting: false),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                      child: _declining
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: theme.colorScheme.primary),
                            )
                          : const Text('Decline'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SentTab extends ConsumerWidget {
  const SentTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(connectionsRepositoryProvider);

    Future<void> withdraw(ConnectionRequest request) async {
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);

      if (!await _run(context, ref, () => repository.cancel(request.id))) return;

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Request to ${request.displayName} withdrawn'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () async {
                try {
                  await repository.sendRequest(request.userId);
                } catch (e) {
                  if (!showServiceTierLimit(navigator, e)) {
                    messenger.showError(e);
                  }
                }

                if (context.mounted) refreshConnections(ref);
              },
            ),
          ),
        );
    }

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
            onTap: () => context.push(
          '/discover/${request.userId}',
          extra: ProfilePreview(displayName: request.displayName, avatarUrl: request.avatarUrl),
        ),
            trailing: TextButton(onPressed: () => withdraw(request), child: const Text('Withdraw')),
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
      loading: () => const SkeletonList(count: 6, padding: EdgeInsets.only(top: 8)),
      error: (e, _) => ErrorRetryView.fromError(e, onRetry: onRetry),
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
