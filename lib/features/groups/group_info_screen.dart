import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import '../chat/time_format.dart';
import 'groups_providers.dart';
import 'models.dart';

class GroupInfoScreen extends ConsumerStatefulWidget {
  const GroupInfoScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  var _busy = false;

  String get id => widget.groupId;

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = true,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: destructive ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error) : null,
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return confirmed == true;
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;

    final messenger = ScaffoldMessenger.of(context);

    setState(() => _busy = true);

    try {
      await action();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveChat() async {
    await ref.read(conversationsProvider.notifier).refresh();

    if (mounted) context.go('/chats');
  }

  Future<void> _leave(GroupDetail group) async {
    final myId = ref.read(sessionProvider).value?.id;

    if (myId == null) return;

    final confirmed = await _confirm(
      title: 'Leave ${group.name}?',
      message: group.isOwner
          ? 'You\'re the owner. The member who has been here longest becomes the owner.'
          : 'You\'ll stop receiving messages from this group.',
      confirmLabel: 'Leave',
    );

    if (!confirmed) return;

    await _run(() async {
      await ref.read(groupsRepositoryProvider).removeMember(id, myId);
      await _leaveChat();
    });
  }

  Future<void> _delete(GroupDetail group) async {
    final confirmed = await _confirm(
      title: 'Delete ${group.name}?',
      message: 'The group and all its messages are deleted for everyone.',
      confirmLabel: 'Delete',
    );

    if (!confirmed) return;

    await _run(() async {
      await ref.read(groupsRepositoryProvider).delete(id);
      await _leaveChat();
    });
  }

  Future<void> _remove(GroupDetail group, GroupMember member) async {
    final confirmed = await _confirm(
      title: 'Remove ${member.displayName}?',
      message: 'They\'ll no longer be able to see this group.',
      confirmLabel: 'Remove',
    );

    if (!confirmed) return;

    await _run(() async {
      await ref.read(groupsRepositoryProvider).removeMember(id, member.userId);
      ref.invalidate(groupProvider(id));
    });
  }

  Future<void> _edit(GroupDetail group) async {
    final name = TextEditingController(text: group.name);
    final description = TextEditingController(text: group.description ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit group'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Group name', counterText: ''),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                maxLength: 500,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Description', counterText: ''),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: name.text.trim().isEmpty ? null : () => Navigator.pop(context, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final newName = name.text.trim();
    final newDescription = description.text.trim();

    name.dispose();
    description.dispose();

    if (saved != true) return;

    await _run(() async {
      await ref.read(groupsRepositoryProvider).update(
            id,
            name: newName,
            description: newDescription.isEmpty ? null : newDescription,
          );
      ref.invalidate(groupProvider(id));
      await ref.read(conversationsProvider.notifier).refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final myId = ref.watch(sessionProvider).value?.id;
    final group = ref.watch(groupProvider(id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Group info'),
        actions: [
          if (group.value?.isOwner ?? false)
            IconButton(
              tooltip: 'Edit group',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _busy ? null : () => _edit(group.requireValue),
            ),
        ],
      ),
      body: group.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ApiException.from(e).statusCode == 404 ? 'This group isn\'t available.' : ApiException.from(e).message,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => ref.invalidate(groupProvider(id)), child: const Text('Try again')),
              ],
            ),
          ),
        ),
        data: (group) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: GroupAvatar(size: 84)),
                    const SizedBox(height: 14),
                    Text(
                      group.name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(fontSize: 28),
                    ),
                    if (group.description != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        group.description!,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Created ${formatDay(group.createdAt)} · ${group.members.length} members',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        const Expanded(child: SectionLabel('Members')),
                        if (group.isOwner)
                          FilledButton.tonalIcon(
                            onPressed: _busy ? null : () => context.push('/chats/$id/group/add'),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add people'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 40),
                              padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
                              shape: const StadiumBorder(),
                              backgroundColor: scheme.primaryContainer,
                              foregroundColor: AppColors.irisDeep,
                              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (final member in group.members)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Opacity(
                          opacity: member.isDeactivated ? 0.5 : 1,
                          child: UserAvatar(name: member.displayName, url: member.avatarUrl),
                        ),
                        title: Text(
                          member.userId == myId ? '${member.displayName} (you)' : member.displayName,
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: member.isDeactivated ? const Text('Deactivated') : null,
                        onTap: member.userId == myId || member.isDeactivated
                            ? null
                            : () => context.push('/discover/${member.userId}'),
                        trailing: member.isOwner
                            ? InfoChip(
                                label: 'Owner',
                                background: scheme.secondaryContainer,
                                foreground: scheme.onSecondaryContainer,
                              )
                            : group.isOwner && member.userId != myId
                                ? IconButton(
                                    tooltip: 'Remove',
                                    icon: const Icon(Icons.person_remove_outlined),
                                    onPressed: _busy ? null : () => _remove(group, member),
                                  )
                                : null,
                      ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _leave(group),
                      icon: const Icon(Icons.logout),
                      label: const Text('Leave group'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.dangerBorder, width: 2),
                      ),
                    ),
                    if (group.isOwner) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _busy ? null : () => _delete(group),
                        style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                        child: _busy ? const ButtonSpinner() : const Text('Delete group'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
