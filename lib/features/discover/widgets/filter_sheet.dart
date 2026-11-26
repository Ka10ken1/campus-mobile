import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/picker_field.dart';
import '../../../shared/models/enrollment.dart';
import '../../onboarding/onboarding_providers.dart';
import '../discover_providers.dart';
import '../data/models.dart';

/// Edits the discovery filters and pops the result; dismissing the sheet keeps the current ones.
class FilterSheet extends ConsumerStatefulWidget {
  const FilterSheet({super.key, required this.initial, required this.allUniversities, this.myUniversity});

  final DiscoverFilters initial;

  /// Without cross-university discovery the only university to filter by is the user's own.
  final bool allUniversities;
  final University? myUniversity;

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
    final mine = widget.myUniversity;
    final universityOptions = widget.allUniversities
        ? [
            for (final option in universities ?? <UniversityOption>[])
              PickerOption(
                value: University(id: option.id, name: option.name),
                label: option.name,
                subtitle: '${option.city}, ${option.country}',
              ),
          ]
        : [if (mine != null) PickerOption(value: mine, label: mine.name)];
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
            PickerField<University>(
              label: 'University',
              icon: Icons.school_outlined,
              anyLabel: 'Any university',
              enabled: !widget.allUniversities || universities != null,
              value: _university,
              valueLabel: _university?.name,
              options: universityOptions,
              onChanged: (value) => setState(() => _university = value),
            ),
            if (!widget.allUniversities) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Finding students at other universities is part of Pro.',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            PickerField<FieldOfStudy>(
              label: 'Field of study',
              icon: Icons.menu_book_outlined,
              anyLabel: 'Any field',
              enabled: fields != null,
              value: _fieldOfStudy,
              valueLabel: _fieldOfStudy?.name,
              options: [for (final field in fields ?? <FieldOfStudy>[]) PickerOption(value: field, label: field.name)],
              onChanged: (value) => setState(() => _fieldOfStudy = value),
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
