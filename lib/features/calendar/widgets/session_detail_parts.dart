import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/skeleton.dart';
import '../data/models.dart';
import 'session_widgets.dart';

class PeopleSection extends StatelessWidget {
  const PeopleSection({super.key, required this.status, required this.people, required this.myId});

  final RsvpStatus status;
  final List<SessionParticipant> people;
  final String? myId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (background, foreground) = rsvpColors(status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(rsvpIcon(status), size: 18, color: foreground),
            const SizedBox(width: 8),
            SectionLabel('${status.label} · ${people.length}'),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: background.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(20)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (final person in people)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      UserAvatar(name: person.displayName, url: person.avatarUrl, radius: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          person.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (person.userId == myId)
                        const InfoChip(label: 'You', background: AppColors.ink, foreground: Colors.white),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class SessionLoading extends StatelessWidget {
  const SessionLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final light = onPrimary.withValues(alpha: 0.28);

    return Scaffold(
      body: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          HeroHeader(
            padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 4, 8, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  tooltip: 'Back',
                  icon: Icon(Icons.arrow_back_rounded, color: onPrimary),
                  onPressed: () => context.pop(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Skeleton(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLine(widthFactor: 0.65, height: 26, color: light),
                        const SizedBox(height: 14),
                        SkeletonLine(widthFactor: 0.5, height: 14, color: light),
                        const SizedBox(height: 8),
                        SkeletonLine(widthFactor: 0.4, height: 14, color: light),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Skeleton(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkeletonBox(height: 48, radius: 24),
                  SizedBox(height: 24),
                  SkeletonLine(widthFactor: 0.3, height: 14),
                  SizedBox(height: 10),
                  SkeletonCard(height: 120),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
