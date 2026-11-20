import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../chat/chat_providers.dart';
import '../chat/report_sheet.dart';
import '../auth/session_controller.dart';
import '../connections/connections_providers.dart';
import '../connections/models.dart';
import '../profile/profile_view.dart';
import 'discover_providers.dart';
import 'models.dart';
import '../service_tier/limit_dialog.dart';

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

    final navigator = Navigator.of(context);

    setState(() => _busy = true);

    try {
      await action();
    } catch (e) {
      if (mounted && !showServiceTierLimit(navigator, e)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      }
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
    final confirmed = await confirmDestructive(
      context,
      title: 'Remove ${student.displayName}?',
      message: 'You\'ll no longer be connected. You can send a new request later.',
      confirmLabel: 'Remove',
    );

    if (!confirmed) return;

    await _connection(() => ref.read(connectionsRepositoryProvider).removeConnection(id));

    if (mounted) showInfoSnack(context, 'Removed ${student.displayName}');
  }

  /// Withdraws my pending request, with a way to send it again.
  Future<void> _cancelRequest(StudentProfile student, String requestId) async {
    final connections = ref.read(connectionsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await _connection(() => connections.cancel(requestId));

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Request cancelled'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await connections.sendRequest(id);
              } catch (e) {
                if (!showServiceTierLimit(navigator, e)) {
                  messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
                }
              }

              if (mounted) refreshConnections(ref, profileId: id);
            },
          ),
        ),
      );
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
        onPressed: _busy ? null : () => _cancelRequest(student, connection.requestId),
        icon: const Icon(Icons.schedule),
        label: const Text('Cancel request'),
      ),
    };

    final buttons = <Widget>[?connectionAction, ?messageButton];

    if (buttons.isEmpty) return null;

    final respondingToRequest = connection != null && !connection.isAccepted && connection.isIncoming;

    if (buttons.length == 2 && !respondingToRequest) {
      return Row(spacing: 10, children: [for (final button in buttons) Expanded(child: button)]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: buttons);
  }

  Future<void> _block(StudentProfile student) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Block ${student.displayName}?',
      message:
          'They won\'t be able to message you or find you in Discover, and you won\'t see them either. '
          'They aren\'t told that you blocked them. You can unblock them later from Settings.',
      confirmLabel: 'Block',
    );

    if (!confirmed || !mounted) return;

    final chat = ref.read(chatRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);

    await _run(() async {
      await chat.block(id);
      refreshConnections(ref, profileId: id);
    });

    // _run reports failures itself; only confirm if the profile now reads as blocked.
    if (!mounted || ref.read(studentProfileProvider(id)).value?.isBlocked != true) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Blocked ${student.displayName}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () async {
              try {
                await chat.unblock(id);
              } catch (e) {
                messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
              }

              if (mounted) ref.invalidate(studentProfileProvider(id));
            },
          ),
        ),
      );
  }

  Future<void> _report(StudentProfile student) => showReportSheet(
    context,
    title: 'Report ${student.displayName}',
    submit: (reason, details) => ref.read(chatRepositoryProvider).report(userId: id, reason: reason, details: details),
  );

  Future<void> _unblock(StudentProfile student) async {
    await _run(() async {
      await ref.read(chatRepositoryProvider).unblock(id);
      ref.invalidate(studentProfileProvider(id));
    });

    if (mounted) showInfoSnack(context, 'Unblocked ${student.displayName}');
  }

  Widget _blockedNotice(StudentProfile student) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          'You blocked ${student.displayName}. They can\'t message you.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _unblock(student),
          icon: const Icon(Icons.lock_open_outlined),
          label: const Text('Unblock'),
        ),
      ],
    );
  }

  Widget _circleButton({required IconData icon, required String tooltip, required VoidCallback? onPressed}) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        fixedSize: const Size(44, 44),
      ),
      icon: Icon(icon),
    );
  }

  Widget _topBar(StudentProfile? student) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          children: [
            _circleButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
            const Spacer(),
            if (student != null)
              PopupMenuButton<void>(
                enabled: !_busy,
                tooltip: 'More options',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.ink,
                  fixedSize: const Size(44, 44),
                ),
                icon: const Icon(Icons.more_vert),
                itemBuilder: (_) => [
                  if (student.connection?.isAccepted ?? false)
                    menuItem(
                      icon: Icons.person_remove_outlined,
                      label: 'Remove connection',
                      destructive: true,
                      onTap: () => _removeConnection(student),
                    ),
                  menuItem(
                    icon: Icons.flag_outlined,
                    label: 'Report',
                    destructive: true,
                    onTap: () => _report(student),
                  ),
                  student.isBlocked
                      ? menuItem(icon: Icons.lock_open_outlined, label: 'Unblock', onTap: () => _unblock(student))
                      : menuItem(icon: Icons.block, label: 'Block', destructive: true, onTap: () => _block(student)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(studentProfileProvider(id));
    final me = ref.watch(sessionProvider).value;
    final myInterests = {for (final interest in me?.interests ?? <String>[]) interest.toLowerCase()};
    final coverHeight = MediaQuery.paddingOf(context).top + 110;

    return Scaffold(
      body: profile.when(
        loading: () => Stack(
          children: [
            const Center(child: CircularProgressIndicator()),
            Positioned(top: 0, left: 0, right: 0, child: _topBar(null)),
          ],
        ),
        error: (e, _) => Stack(
          children: [
            Center(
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
            Positioned(top: 0, left: 0, right: 0, child: _topBar(null)),
          ],
        ),
        data: (student) {
          final enrollment = student.currentEnrollment;
          final mine = me?.currentEnrollment;

          return RefreshIndicator(
            onRefresh: () => ref.refresh(studentProfileProvider(id).future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                Stack(
                  children: [
                    Positioned(top: 0, left: 0, right: 0, height: coverHeight, child: const _Cover()),
                    Padding(
                      padding: EdgeInsets.fromLTRB(20, coverHeight - 44, 20, 32),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: ProfileView(
                            displayName: student.displayName,
                            avatarUrl: student.avatarUrl,
                            isStudent: student.isStudent,
                            bio: student.bio,
                            interests: student.interests,
                            canTeach: student.canTeach,
                            wantsToLearn: student.wantsToLearn,
                            myCanTeach: {for (final skill in me?.canTeach ?? <String>[]) skill.toLowerCase()},
                            myWantsToLearn: {for (final skill in me?.wantsToLearn ?? <String>[]) skill.toLowerCase()},
                            enrollment: enrollment,
                            sharedInterests: myInterests,
                            sameUniversity: enrollment != null && enrollment.university == mine?.university,
                            sameField: enrollment != null && enrollment.fieldOfStudy == mine?.fieldOfStudy,
                            action: student.isBlocked ? _blockedNotice(student) : _actions(student),
                          ),
                        ),
                      ),
                    ),
                    Positioned(top: 0, left: 0, right: 0, child: _topBar(student)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Container(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Stack(
          children: [
            Positioned(
              top: -50,
              right: -30,
              child: Container(
                width: 160,
                height: 160,
                decoration: const BoxDecoration(color: AppColors.sun, shape: BoxShape.circle),
              ),
            ),
            Positioned(
              bottom: -60,
              left: 120,
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(color: AppColors.mintContainer, shape: BoxShape.circle),
              ),
            ),
            Positioned(
              bottom: 30,
              right: 120,
              child: Container(
                width: 14,
                height: 14,
                decoration: const BoxDecoration(color: AppColors.coral, shape: BoxShape.circle),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
