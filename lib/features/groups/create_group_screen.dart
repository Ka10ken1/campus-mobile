import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../chat/chat_providers.dart';
import '../connections/connections_providers.dart';
import 'connection_picker.dart';
import 'groups_providers.dart';

// One slot is taken by the creator.
const _maxMembers = 49;

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  final _selected = <String>{};
  var _creating = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _toggle(String userId) => setState(() {
        if (!_selected.remove(userId)) _selected.add(userId);
      });

  Future<void> _create() async {
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _creating = true);

    try {
      final group = await ref.read(groupsRepositoryProvider).create(
            name: _name.text.trim(),
            description: _description.text.trim().isEmpty ? null : _description.text.trim(),
            memberIds: _selected.toList(),
          );

      await ref.read(conversationsProvider.notifier).refresh();

      if (!mounted) return;

      // Replaces this screen, so back from the new chat returns to the chat list.
      context.pushReplacement('/chats/${group.id}');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canCreate = !_creating && _name.text.trim().isNotEmpty && _selected.isNotEmpty;
    final chosen = [
      for (final connection in ref.watch(connectionsProvider).value ?? const [])
        if (_selected.contains(connection.userId)) connection,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('New group')),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: canCreate ? _create : null,
                    child: _creating
                        ? const ButtonSpinner()
                        : Text(
                            _selected.isEmpty
                                ? 'Create group'
                                : _selected.length == 1
                                    ? 'Create group with 1 person'
                                    : 'Create group with ${_selected.length} people',
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _name,
                      maxLength: 100,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Group name', counterText: ''),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _description,
                      maxLength: 500,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Description (optional)', counterText: ''),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        const Expanded(child: SectionLabel('Add people')),
                        Text(
                          '${_selected.length} selected · only your connections',
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                    if (chosen.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: chosen.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final connection = chosen[index];

                            return InputChip(
                              avatar: UserAvatar(
                                name: connection.displayName,
                                url: connection.avatarUrl,
                                radius: 14,
                              ),
                              label: Text(connection.displayName.split(' ').first),
                              backgroundColor: theme.colorScheme.primaryContainer,
                              labelStyle: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onPrimaryContainer,
                              ),
                              onDeleted: () => _toggle(connection.userId),
                              deleteButtonTooltipMessage: 'Remove ${connection.displayName}',
                            );
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    ConnectionPicker(selected: _selected, onToggle: _toggle, maxSelected: _maxMembers),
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
