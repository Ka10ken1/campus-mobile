import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../onboarding/models.dart';
import '../onboarding/onboarding_providers.dart';
import 'discover_providers.dart';
import 'models.dart';

/// Edits the discovery filters and pops the result; dismissing the sheet keeps the current ones.
class FilterSheet extends ConsumerStatefulWidget {
  const FilterSheet({super.key, required this.initial});

  final DiscoverFilters initial;

  @override
  ConsumerState<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<FilterSheet> {
  late University? _university = widget.initial.university;
  late FieldOfStudy? _fieldOfStudy = widget.initial.fieldOfStudy;
  late DegreeLevel? _degreeLevel = widget.initial.degreeLevel;
  late final _interest = TextEditingController(text: widget.initial.interest);

  @override
  void dispose() {
    _interest.dispose();
    super.dispose();
  }

  void _apply() {
    final interest = _interest.text.trim();

    Navigator.pop(
      context,
      widget.initial.copyWith(
        university: () => _university,
        fieldOfStudy: () => _fieldOfStudy,
        degreeLevel: () => _degreeLevel,
        interest: () => interest.isEmpty ? null : interest,
      ),
    );
  }

  void _clear() => Navigator.pop(context, DiscoverFilters(search: widget.initial.search));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final universities = ref.watch(universitiesProvider).value;
    final fields = ref.watch(fieldsOfStudyProvider).value;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Filters', style: theme.textTheme.titleLarge),
            const SizedBox(height: 20),
            // A dropdown's value must be one of its items, so the selection is only applied once the list
            // has loaded; the key rebuilds the field at that point.
            DropdownButtonFormField<University?>(
              key: ValueKey('university-${universities != null}'),
              initialValue: universities == null ? null : _university,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'University', prefixIcon: Icon(Icons.school_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Any university')),
                for (final option in universities ?? <UniversityOption>[])
                  DropdownMenuItem(
                    value: University(id: option.id, name: option.name),
                    child: Text('${option.name} · ${option.city}'),
                  ),
              ],
              onChanged: universities == null ? null : (value) => setState(() => _university = value),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<FieldOfStudy?>(
              key: ValueKey('field-${fields != null}'),
              initialValue: fields == null ? null : _fieldOfStudy,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Field of study', prefixIcon: Icon(Icons.menu_book_outlined)),
              items: [
                const DropdownMenuItem(value: null, child: Text('Any field')),
                for (final field in fields ?? <FieldOfStudy>[]) DropdownMenuItem(value: field, child: Text(field.name)),
              ],
              onChanged: fields == null ? null : (value) => setState(() => _fieldOfStudy = value),
            ),
            const SizedBox(height: 20),
            Text('Degree', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Any'),
                  selected: _degreeLevel == null,
                  onSelected: (_) => setState(() => _degreeLevel = null),
                ),
                for (final level in DegreeLevel.values)
                  ChoiceChip(
                    label: Text(level.label),
                    selected: _degreeLevel == level,
                    onSelected: (_) => setState(() => _degreeLevel = level),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _interest,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                labelText: 'Interest',
                hintText: 'e.g. Chess',
                prefixIcon: Icon(Icons.interests_outlined),
              ),
              onSubmitted: (_) => _apply(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: _clear, child: const Text('Clear all'))),
                const SizedBox(width: 12),
                Expanded(child: FilledButton(onPressed: _apply, child: const Text('Show students'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
