import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../chat/chat_providers.dart';
import '../auth/session_controller.dart';
import '../connections/connections_providers.dart';
import '../connections/models.dart';
import '../profile/profile_view.dart';
import 'discover_providers.dart';
import 'models.dart';

class StudentProfileScreen extends ConsumerStatefulWidget {
  const StudentProfileScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends ConsumerState<StudentProfileScreen> {
  var _busy = false;

  String get id => widget.id;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      await action();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _message() => _run(() async {
        final conversation = await ref.read(chatRepositoryProvider).startConversation(id);

        if (mounted) context.push('/chats/${conversation.id}');
      });

  Future<void> _connection(Future<void> Function() action) => _run(() async {
        await action();
        refreshConnections(ref, profileId: id);
      });

  Future<void> _removeConnection(StudentProfile student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${student.displayName}?'),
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

    if (confirmed != true) return;

    await _connection(() => ref.read(connectionsRepositoryProvider).removeConnection(id));
  }

  Widget? _actions(StudentProfile student) {
    final connections = ref.read(connectionsRepositoryProvider);
    final connection = student.connection;

    final messageButton = !student.canMessage
        ? null
        : connection == null
            ? OutlinedButton.icon(
                onPressed: _busy ? null : _message,
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Message'),
              )
            : FilledButton.icon(
                onPressed: _busy ? null : _message,
                icon: _busy ? const ButtonSpinner() : const Icon(Icons.chat_bubble_outline),
                label: const Text('Message'),
              );

    final connectionAction = switch (connection) {
      null => FilledButton.icon(
          onPressed: _busy ? null : () => _connection(() => connections.sendRequest(id)),
          icon: _busy ? const ButtonSpinner() : const Icon(Icons.person_add_alt_1_outlined),
          label: const Text('Connect'),
        ),
      ProfileConnection(isAccepted: true) => null,
      ProfileConnection(isIncoming: true) => Row(
          spacing: 12,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => _connection(() => connections.decline(connection.requestId)),
                child: const Text('Decline'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : () => _connection(() => connections.accept(connection.requestId)),
                child: const Text('Accept'),
              ),
            ),
          ],
        ),
      ProfileConnection() => OutlinedButton.icon(
          onPressed: _busy ? null : () => _connection(() => connections.cancel(connection.requestId)),
          icon: const Icon(Icons.schedule),
          label: const Text('Request sent · Cancel'),
        ),
    };

    final buttons = <Widget>[?connectionAction, ?messageButton];

    if (buttons.isEmpty) return null;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: buttons);
  }

  Future<void> _block(StudentProfile student) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Block ${student.displayName}?'),
        content: const Text(
          'They won\'t be able to message you or find you in Discover, and you won\'t see them either. '
          'They aren\'t told that you blocked them.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            child: const Text('Block'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _run(() async {
      await ref.read(chatRepositoryProvider).block(id);
      refreshConnections(ref, profileId: id);
    });
  }

  Future<void> _unblock() => _run(() async {
        await ref.read(chatRepositoryProvider).unblock(id);
        ref.invalidate(studentProfileProvider(id));
      });

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(studentProfileProvider(id));
    final student = profile.value;
    final myInterests = {
      for (final interest in ref.watch(sessionProvider).value?.interests ?? <String>[]) interest.toLowerCase(),
    };

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (student != null)
            PopupMenuButton<void>(
              enabled: !_busy,
              itemBuilder: (_) => [
                if (student.connection?.isAccepted ?? false)
                  PopupMenuItem(onTap: () => _removeConnection(student), child: const Text('Remove connection')),
                student.isBlocked
                    ? PopupMenuItem(onTap: _unblock, child: const Text('Unblock'))
                    : PopupMenuItem(onTap: () => _block(student), child: const Text('Block')),
              ],
            ),
        ],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Hidden profiles answer 404, same as missing ones.
                Text(
                  ApiException.from(e).statusCode == 404
                      ? 'This profile isn\'t available.'
                      : ApiException.from(e).message,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(studentProfileProvider(id)),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (student) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: ProfileView(
                  displayName: student.displayName,
                  avatarUrl: student.avatarUrl,
                  isStudent: student.isStudent,
                  bio: student.bio,
                  interests: student.interests,
                  enrollment: student.currentEnrollment,
                  sharedInterests: myInterests,
                  action: student.isBlocked ? null : _actions(student),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
