import 'package:flutter/material.dart';

import '../../connections/widgets/connection_picker.dart';

/// Pick who to invite from my connections.
class InviteSheet extends StatefulWidget {
  const InviteSheet({super.key, required this.initial});

  final Set<String> initial;

  @override
  State<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<InviteSheet> {
  // The API allows at most this many invitations per session.
  static const _max = 20;

  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(child: Text('Invite people', style: theme.textTheme.titleLarge)),
                Text(
                  '${_selected.length} / $_max',
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: ConnectionPicker(
                selected: _selected,
                maxSelected: _max,
                onToggle: (id) => setState(() {
                  if (!_selected.remove(id)) _selected.add(id);
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context, _selected), child: const Text('Done')),
            ),
          ),
        ],
      ),
    );
  }
}
