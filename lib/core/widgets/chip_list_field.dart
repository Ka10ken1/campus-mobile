import 'package:flutter/material.dart';

/// A titled list of removable chips with a text field that adds new ones; used for interests and skills.
class ChipListField extends StatefulWidget {
  const ChipListField({
    super.key,
    required this.title,
    required this.noun,
    required this.addLabel,
    required this.hint,
    required this.icon,
    required this.items,
    required this.onChanged,
    this.maxItems = 10,
    this.maxLength = 40,
  });

  final String title;

  /// Plural name for the limit message, e.g. "interests".
  final String noun;
  final String addLabel;
  final String hint;
  final IconData icon;
  final List<String> items;
  final ValueChanged<List<String>> onChanged;
  final int maxItems;
  final int maxLength;

  @override
  State<ChipListField> createState() => _ChipListFieldState();
}

class _ChipListFieldState extends State<ChipListField> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    final value = _controller.text.trim().replaceAll(RegExp(r'\s+'), ' ');

    _controller.clear();

    if (value.isEmpty) return;

    if (widget.items.any((x) => x.toLowerCase() == value.toLowerCase())) return;

    widget.onChanged([...widget.items, value]);
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = widget.items.length < widget.maxItems;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        if (widget.items.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in widget.items)
                InputChip(
                  label: Text(item),
                  onDeleted: () => widget.onChanged([...widget.items]..remove(item)),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _controller,
          enabled: canAdd,
          maxLength: widget.maxLength,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: canAdd ? widget.addLabel : 'You can add up to ${widget.maxItems} ${widget.noun}',
            hintText: widget.hint,
            prefixIcon: Icon(widget.icon),
            suffixIcon: IconButton(
              tooltip: 'Add',
              icon: const Icon(Icons.add),
              onPressed: canAdd ? _add : null,
            ),
          ),
          onSubmitted: (_) => _add(),
        ),
      ],
    );
  }
}
