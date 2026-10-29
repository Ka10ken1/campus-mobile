import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../chat/chat_providers.dart';
import '../profile/studies_card.dart';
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
      ref.invalidate(studentProfileProvider(id));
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

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (student != null)
            PopupMenuButton<void>(
              enabled: !_busy,
              itemBuilder: (_) => [
                student.isBlocked
                    ? PopupMenuItem(onTap: _unblock, child: const Text('Unblock'))
                    : PopupMenuItem(onTap: () => _block(student), child: const Text('Block')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: student == null ? null : _MessageBar(student: student, busy: _busy, onMessage: _message),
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
        data: (student) => _ProfileBody(student: student),
      ),
    );
  }
}

class _MessageBar extends StatelessWidget {
  const _MessageBar({required this.student, required this.busy, required this.onMessage});

  final StudentProfile student;
  final bool busy;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason = student.isBlocked
        ? 'You blocked ${student.displayName}. Unblock them from the menu to message them.'
        : '${student.displayName} isn\'t accepting messages from you.';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: student.canMessage
            ? FilledButton.icon(
                onPressed: busy ? null : onMessage,
                icon: busy ? const ButtonSpinner() : const Icon(Icons.chat_bubble_outline),
                label: const Text('Message'),
              )
            : Text(
                reason,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.student});

  final StudentProfile student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enrollment = student.currentEnrollment;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: UserAvatar(name: student.displayName, url: student.avatarUrl, radius: 48)),
                const SizedBox(height: 16),
                Text(student.displayName, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                if (student.isStudent) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.sun, borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified, size: 16, color: AppColors.ink),
                          const SizedBox(width: 6),
                          Text('Verified student', style: theme.textTheme.labelLarge?.copyWith(color: AppColors.ink)),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (student.bio != null || student.interests.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('About', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          if (student.bio != null) Text(student.bio!, style: theme.textTheme.bodyLarge),
                          if (student.bio != null && student.interests.isNotEmpty) const SizedBox(height: 16),
                          if (student.interests.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final interest in student.interests)
                                  Chip(
                                    label: Text(interest),
                                    backgroundColor: theme.colorScheme.secondaryContainer,
                                    labelStyle: TextStyle(color: theme.colorScheme.onSecondaryContainer),
                                    side: BorderSide.none,
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (enrollment != null) StudiesCard(enrollment: enrollment),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
