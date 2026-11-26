import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/theme.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../auth/session_controller.dart';
import '../../data/models.dart';
import '../../discover_providers.dart';
import '../student_card.dart';

/// The best matches at one university, with a way into the full list.
class UniversitySheet extends ConsumerStatefulWidget {
  const UniversitySheet({
    super.key,
    required this.university,
    required this.isHome,
    required this.filters,
    required this.allUniversities,
  });

  final MapUniversity university;
  final bool isHome;
  final DiscoverFilters filters;
  final bool allUniversities;

  @override
  ConsumerState<UniversitySheet> createState() => _UniversitySheetState();
}

class _UniversitySheetState extends ConsumerState<UniversitySheet> {
  static const _shown = 3;

  late Future<PagedResult<StudentSummary>> _students = _fetch();

  Future<PagedResult<StudentSummary>> _fetch() => ref.read(discoverRepositoryProvider).discover(
        widget.filters.copyWith(university: () => widget.university.university),
        page: 1,
        allUniversities: widget.allUniversities,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final university = widget.university;
    final count = university.studentCount;
    final me = ref.watch(sessionProvider).value?.currentEnrollment;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(university.name, style: theme.textTheme.titleLarge?.copyWith(fontSize: 22)),
              const SizedBox(height: 4),
              Text(
                '${_distanceLabel(university, isHome: widget.isHome)} · $count ${count == 1 ? 'student matches' : 'students match'}',
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: FutureBuilder<PagedResult<StudentSummary>>(
                  future: _students,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(ApiException.from(snapshot.error!).message, textAlign: TextAlign.center),
                          TextButton(
                            onPressed: () => setState(() => _students = _fetch()),
                            child: const Text('Try again'),
                          ),
                        ],
                      );
                    }

                    final students = snapshot.data?.items.take(_shown).toList();

                    if (students == null) {
                      return const Skeleton(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [SkeletonCard(height: 84), SkeletonCard(height: 84), SkeletonCard(height: 84)],
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: students.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final student = students[index];

                        return StudentCard(
                          key: ValueKey(student.id),
                          student: student,
                          me: me,
                          onTap: () => context.push('/discover/${student.id}', extra: ProfilePreview.fromSummary(student)),
                        );
                      },
                    );
                  },
                ),
              ),
              if (count > _shown) ...[
                const SizedBox(height: 14),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), foregroundColor: AppColors.ink),
                  child: Text('See all $count students'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showLockedUniversitySheet(BuildContext context, MapUniversity university) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      final count = university.studentCount;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(17)),
                    child: const Icon(Icons.lock_outline, color: AppColors.sun),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${university.name} · ${_distanceLabel(university, isHome: false).replaceFirst(' from your campus', ' away')}',
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                        Text('Other universities are part of Pro', style: theme.textTheme.titleLarge?.copyWith(fontSize: 21)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'On Free you can find students at your university and at universities within 5 km of it. '
                'With Pro you can meet students at every university.',
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: const Color(0xFFF3EFF7), borderRadius: BorderRadius.circular(18)),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: count == 1 ? '1 student' : '$count students',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' here match your filters'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(backgroundColor: AppColors.ink),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Distance from the user's campus, worded for a sheet's subtitle.
String _distanceLabel(MapUniversity university, {required bool isHome}) {
  if (isHome) return 'Your campus';

  final meters = university.distanceMeters;

  if (meters == null) return university.name;

  return meters < 1000 ? '${meters.round()} m from your campus' : '${(meters / 1000).toStringAsFixed(1)} km from your campus';
}
