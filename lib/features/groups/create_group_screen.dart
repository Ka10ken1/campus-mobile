import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../chat/chat_providers.dart';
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

    return Scaffold(
      appBar: AppBar(title: const Text('New group')),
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
                    Text('Add people', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Only people you\'re connected with. ${_selected.length} selected.',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 8),
                    ConnectionPicker(selected: _selected, onToggle: _toggle, maxSelected: _maxMembers),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: canCreate ? _create : null,
                      child: _creating ? const ButtonSpinner() : const Text('Create group'),
                    ),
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
