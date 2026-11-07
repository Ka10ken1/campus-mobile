import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../calendar/calendar_providers.dart';
import '../chat/chat_providers.dart';
import '../chat/chat_realtime.dart';
import '../chat/models.dart';
import '../connections/connections_providers.dart';
import '../connections/models.dart';

/// Bottom navigation between the signed-in tabs; each tab keeps its own navigation stack.
/// The chat connection lives as long as this shell, i.e. while the user is signed in and enrolled.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late final ChatRealtime _realtime;
  late final StreamSubscription<Conversation> _addedToGroup;
  late final StreamSubscription<ConnectionEvent> _requestReceived;
  late final StreamSubscription<ConnectionEvent> _requestAccepted;
  late final StreamSubscription<String> _sessionInvited;

  @override
  void initState() {
    super.initState();
    _realtime = ref.read(chatRealtimeProvider)..connect();
    _addedToGroup = ref.read(addedToGroupProvider).stream.listen(_onAddedToGroup);
    _requestReceived = _realtime.connectionRequestReceived.listen(_onRequestReceived);
    _requestAccepted = _realtime.connectionRequestAccepted.listen(_onRequestAccepted);
    _sessionInvited = _realtime.studySessionInvited.listen(_onSessionInvited);
  }

  /// Looks up who an event is about. The lists refresh on the same event, so wait for them.
  Future<void> _notify({
    required Future<String?> Function() name,
    required String Function(String name) message,
    required String actionLabel,
    required String route,
  }) async {
    String? who;

    try {
      who = await name();
    } catch (_) {
      // The lists may fail to load; fall back to a generic message.
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message(who ?? 'Someone')),
          action: SnackBarAction(label: actionLabel, onPressed: () => context.push(route)),
        ),
      );
  }

  void _onRequestReceived(ConnectionEvent event) => _notify(
        name: () async {
          final requests = await ref.read(incomingRequestsProvider.future);

          return requests.where((x) => x.userId == event.userId).firstOrNull?.displayName;
        },
        message: (name) => '$name wants to connect',
        actionLabel: 'View',
        route: '/profile/connections',
      );

  void _onRequestAccepted(ConnectionEvent event) => _notify(
        name: () async {
          final connections = await ref.read(connectionsProvider.future);

          return connections.where((x) => x.userId == event.userId).firstOrNull?.displayName;
        },
        message: (name) => '$name accepted your request',
        actionLabel: 'View',
        route: '/discover/${event.userId}',
      );

  Future<void> _onSessionInvited(String sessionId) async {
    ref.invalidate(sessionInvitationsProvider);

    String message = 'You were invited to a study session';

    try {
      final session = await ref.read(calendarRepositoryProvider).getSession(sessionId);
      final host = session.participants.where((x) => x.userId == session.createdById).firstOrNull?.displayName;

      message = '${host ?? 'Someone'} invited you to ${session.title}';
    } catch (_) {
      // Fall back to the generic message if the session can't be loaded right now.
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(label: 'View', onPressed: () => context.push('/plan/session/$sessionId')),
        ),
      );
  }

  void _onAddedToGroup(Conversation group) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('You were added to ${group.title}'),
          action: SnackBarAction(label: 'Open', onPressed: () => context.push('/chats/${group.id}')),
        ),
      );
  }

  @override
  void dispose() {
    _addedToGroup.cancel();
    _requestReceived.cancel();
    _requestAccepted.cancel();
    _sessionInvited.cancel();
    _realtime.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.navigationShell;
    final unreadChats = ref.watch(unreadChatsProvider);

    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          // Tapping the current tab again returns it to its first page.
          onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore),
              label: 'Discover',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: unreadChats > 0,
                label: Text(unreadChats > 99 ? '99+' : '$unreadChats'),
                child: const Icon(Icons.chat_bubble_outline),
              ),
              selectedIcon: Badge(
                isLabelVisible: unreadChats > 0,
                label: Text(unreadChats > 99 ? '99+' : '$unreadChats'),
                child: const Icon(Icons.chat_bubble),
              ),
              label: 'Chats',
              tooltip: unreadChats > 0 ? 'Chats, $unreadChats unread' : 'Chats',
            ),
            const NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: 'Plan',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
