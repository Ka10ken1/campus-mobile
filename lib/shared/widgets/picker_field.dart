import 'package:flutter/material.dart';

import '../../core/theme.dart';

class PickerOption<T> {
  const PickerOption({required this.value, required this.label, this.subtitle});

  final T value;
  final String label;
  final String? subtitle;
}

/// A form field that opens a searchable bottom sheet to pick one option, instead of a stock dropdown.
/// [anyLabel] adds a first option that clears the choice, e.g. "Any university".
class PickerField<T extends Object> extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.icon,
    required this.options,
    required this.onChanged,
    this.value,
    this.valueLabel,
    this.anyLabel,
    this.enabled = true,
  });

  final String label;
  final IconData icon;
  final List<PickerOption<T>> options;
  final ValueChanged<T?> onChanged;
  final T? value;

  /// What to show for [value]; passed in because [options] may not have loaded yet.
  final String? valueLabel;
  final String? anyLabel;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    final result = await showModalBottomSheet<(T?,)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _PickerSheet<T>(title: label, options: options, selected: value, anyLabel: anyLabel),
    );

    if (result != null) onChanged(result.$1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = valueLabel ?? (value == null ? anyLabel : null);
    final isAny = value == null && anyLabel != null;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      value: text ?? '',
      excludeSemantics: true,
      child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: enabled ? () => _open(context) : null,
      child: InputDecorator(
        isEmpty: text == null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
          enabled: enabled,
        ),
        child: text == null
            ? null
            : Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge?.copyWith(color: isAny ? theme.colorScheme.onSurfaceVariant : null),
              ),
      ),
      ),
    );
  }
}

class _PickerSheet<T extends Object> extends StatefulWidget {
  const _PickerSheet({required this.title, required this.options, required this.selected, required this.anyLabel});

  final String title;
  final List<PickerOption<T>> options;
  final T? selected;
  final String? anyLabel;

  @override
  State<_PickerSheet<T>> createState() => _PickerSheetState<T>();
}

class _PickerSheetState<T extends Object> extends State<_PickerSheet<T>> {
  // Below this many options a search field is more clutter than help.
  static const _searchThreshold = 7;

  var _query = '';

  Widget _tile(
    BuildContext context, {
    required String title,
    String? subtitle,
    required bool selected,
    required T? value,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        selected: selected,
        selectedTileColor: theme.colorScheme.primaryContainer,
        selectedColor: theme.colorScheme.onPrimaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        title: Text(title, style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: selected ? const Icon(Icons.check_circle, color: AppColors.iris) : null,
        onTap: () => Navigator.pop(context, (value,)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _query.trim().toLowerCase();
    final visible = widget.options
        .where(
          (x) =>
              query.isEmpty ||
              x.label.toLowerCase().contains(query) ||
              (x.subtitle?.toLowerCase().contains(query) ?? false),
        )
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title, style: theme.textTheme.titleLarge),
              ),
            ),
            if (widget.options.length > _searchThreshold)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  decoration: const InputDecoration(hintText: 'Search', prefixIcon: Icon(Icons.search)),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                children: [
                  if (widget.anyLabel != null && query.isEmpty)
                    _tile(context, title: widget.anyLabel!, selected: widget.selected == null, value: null),
                  for (final option in visible)
                    _tile(
                      context,
                      title: option.label,
                      subtitle: option.subtitle,
                      selected: widget.selected == option.value,
                      value: option.value,
                    ),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No matches.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
