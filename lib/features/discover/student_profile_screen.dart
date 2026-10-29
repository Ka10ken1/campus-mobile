import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../profile/studies_card.dart';
import 'discover_providers.dart';
import 'models.dart';

class StudentProfileScreen extends ConsumerWidget {
  const StudentProfileScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(studentProfileProvider(id));

    return Scaffold(
      appBar: AppBar(),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Hidden profiles answer 404, same as missing ones.
                Text(
                  ApiException.from(e).statusCode == 404
                      ? 'This profile isn\'t available.'
                      : ApiException.from(e).message,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(studentProfileProvider(id)),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (student) => _ProfileBody(student: student),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.student});

  final StudentProfile student;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enrollment = student.currentEnrollment;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: UserAvatar(name: student.displayName, url: student.avatarUrl, radius: 48)),
                const SizedBox(height: 16),
                Text(student.displayName, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                if (student.isStudent) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: AppColors.sun, borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.verified, size: 16, color: AppColors.ink),
                          const SizedBox(width: 6),
                          Text('Verified student', style: theme.textTheme.labelLarge?.copyWith(color: AppColors.ink)),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                if (student.bio != null || student.interests.isNotEmpty) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('About', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 12),
                          if (student.bio != null) Text(student.bio!, style: theme.textTheme.bodyLarge),
                          if (student.bio != null && student.interests.isNotEmpty) const SizedBox(height: 16),
                          if (student.interests.isNotEmpty)
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final interest in student.interests)
                                  Chip(
                                    label: Text(interest),
                                    backgroundColor: theme.colorScheme.secondaryContainer,
                                    labelStyle: TextStyle(color: theme.colorScheme.onSecondaryContainer),
                                    side: BorderSide.none,
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (enrollment != null) StudiesCard(enrollment: enrollment),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
