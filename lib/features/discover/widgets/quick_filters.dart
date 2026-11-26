import 'package:flutter/material.dart';

import '../../../shared/models/enrollment.dart';
import '../data/models.dart';

/// One-tap filters for "students like me", plus chips for anything set in the full filter sheet.
class QuickFilters extends StatelessWidget {
  const QuickFilters({super.key, required this.filters, required this.me, required this.showUniversity, required this.onChanged});

  final DiscoverFilters filters;
  final Enrollment? me;

  /// Off on the map, which shows every university anyway.
  final bool showUniversity;
  final ValueChanged<DiscoverFilters> onChanged;

  @override
  Widget build(BuildContext context) {
    final me = this.me;
    final university = filters.university;
    final field = filters.fieldOfStudy;
    final otherUniversity = showUniversity && university != null && university != me?.university;
    final otherField = field != null && field != me?.fieldOfStudy;

    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        children: [
          FilterChip(
            label: const Text('All'),
            selected: filters.activeCount == 0,
            onSelected: (_) => onChanged(DiscoverFilters(search: filters.search)),
          ),
          const SizedBox(width: 8),
          if (me != null) ...[
            if (showUniversity) ...[
              FilterChip(
                label: const Text('My university'),
                selected: university == me.university,
                onSelected: (on) => onChanged(filters.copyWith(university: () => on ? me.university : null)),
              ),
              const SizedBox(width: 8),
            ],
            FilterChip(
              label: const Text('My field'),
              selected: field == me.fieldOfStudy,
              onSelected: (on) => onChanged(filters.copyWith(fieldOfStudy: () => on ? me.fieldOfStudy : null)),
            ),
            const SizedBox(width: 8),
          ],
          for (final level in DegreeLevel.values) ...[
            FilterChip(
              label: Text(level.label),
              selected: filters.degreeLevel == level,
              onSelected: (on) => onChanged(filters.copyWith(degreeLevel: () => on ? level : null)),
            ),
            const SizedBox(width: 8),
          ],
          // Filters from the sheet that the quick chips above can't show.
          if (otherUniversity) ...[
            InputChip(
              label: Text(university.name),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(university: () => null)),
            ),
            const SizedBox(width: 8),
          ],
          if (otherField) ...[
            InputChip(
              label: Text(field.name),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(fieldOfStudy: () => null)),
            ),
            const SizedBox(width: 8),
          ],
          if (filters.interest != null)
            InputChip(
              label: Text('♥ ${filters.interest}'),
              selected: true,
              onDeleted: () => onChanged(filters.copyWith(interest: () => null)),
            ),
        ],
      ),
    );
  }
}
