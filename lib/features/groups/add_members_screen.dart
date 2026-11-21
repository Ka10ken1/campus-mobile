import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/skeleton.dart';
import 'connection_picker.dart';
import 'groups_providers.dart';
import 'models.dart';

const _maxMembers = 50;

class AddMembersScreen extends ConsumerStatefulWidget {
  const AddMembersScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<AddMembersScreen> createState() => _AddMembersScreenState();
}

class _AddMembersScreenState extends ConsumerState<AddMembersScreen> {
  final _selected = <String>{};
  var _adding = false;

  void _toggle(String userId) => setState(() {
        if (!_selected.remove(userId)) _selected.add(userId);
      });

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _adding = true);

    try {
      await ref.read(groupsRepositoryProvider).addMembers(widget.groupId, _selected.toList());
      ref.invalidate(groupProvider(widget.groupId));

      if (mounted) context.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(ApiException.from(e).message)));
      if (mounted) setState(() => _adding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = ref.watch(groupProvider(widget.groupId)).value;
    final existing = <String>{for (final member in group?.members ?? const <GroupMember>[]) member.userId};

    return Scaffold(
      appBar: AppBar(title: const Text('Add people')),
      body: SafeArea(
        child: group == null
            ? const SkeletonList(count: 6, padding: EdgeInsets.only(top: 8))
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ConnectionPicker(
                            selected: _selected,
                            onToggle: _toggle,
                            exclude: existing,
                            maxSelected: _maxMembers - existing.length,
                          ),
                          const SizedBox(height: 24),
                          FilledButton(
                            onPressed: _adding || _selected.isEmpty ? null : _add,
                            child: _adding ? const ButtonSpinner() : Text('Add ${_selected.length}'),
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
