import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/skeleton.dart';
import 'chat_providers.dart';

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  Future<void> _unblock(BuildContext context, WidgetRef ref, String userId, String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final chat = ref.read(chatRepositoryProvider);

    try {
      await chat.unblock(userId);
      ref.invalidate(blockedUsersProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      return;
    }

    if (!context.mounted) return;

    showUndoSnack(context, 'Unblocked $name', () async {
      try {
        await chat.block(userId);
        ref.invalidate(blockedUsersProvider);
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final blocked = ref.watch(blockedUsersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: AsyncSwitcher(
        value: blocked,
        loading: () => const SkeletonList(count: 4, padding: EdgeInsets.only(top: 8)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(e).message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(blockedUsersProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (users) => users.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'You haven\'t blocked anyone. Blocked people can\'t message you or see your profile.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: users.length,
                itemBuilder: (context, index) {
                  final user = users[index];

                  return ListTile(
                    leading: UserAvatar(name: user.displayName, url: user.avatarUrl),
                    title: Text(user.displayName),
                    trailing: Semantics(
                      button: true,
                      label: 'Unblock ${user.displayName}',
                      excludeSemantics: true,
                      child: TextButton(
                        onPressed: () => _unblock(context, ref, user.id, user.displayName),
                        child: const Text('Unblock'),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
