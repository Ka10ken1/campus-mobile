import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/brand.dart';
import '../../auth/session_controller.dart';
import '../../discover/discover_providers.dart';
import '../data/models.dart';

/// Up to three opening lines, most personal first.
List<String> starterMessages({
  required String displayName,
  List<String> sharedInterests = const [],
  String? sharedField,
  String? sharedUniversity,
  String? skillTheyTeach,
}) {
  final firstName = displayName.trim().split(RegExp(r'\s+')).first;

  return [
    if (skillTheyTeach != null) 'Hi $firstName! I saw you can teach $skillTheyTeach, I\'d love to learn 🙌',
    if (sharedInterests.isNotEmpty) 'Hey! I saw you\'re into ${sharedInterests.first} too 😄',
    if (sharedField != null) 'Hi! How are you finding $sharedField so far?',
    if (sharedUniversity != null) 'Hey $firstName! Fellow $sharedUniversity student here 👋',
    'Hi $firstName! 👋',
  ].take(3).toList();
}

/// Shown in an empty chat: what the two students have in common, and starter messages to pick from.
class Icebreaker extends ConsumerWidget {
  const Icebreaker({super.key, required this.otherUser, required this.onStarter});

  final ChatUser otherUser;
  final ValueChanged<String> onStarter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // A hidden or unavailable profile just means fewer details; the chat still works.
    final profile = ref.watch(studentProfileProvider(otherUser.id)).value;
    final me = ref.watch(sessionProvider).value;

    final theirs = profile?.currentEnrollment;
    final mine = me?.currentEnrollment;
    final sameUniversity = theirs != null && theirs.university == mine?.university;
    final sameField = theirs != null && theirs.fieldOfStudy == mine?.fieldOfStudy;
    final myInterests = {for (final interest in me?.interests ?? <String>[]) interest.toLowerCase()};
    final sharedInterests = [
      for (final interest in profile?.interests ?? <String>[])
        if (myInterests.contains(interest.toLowerCase())) interest,
    ];

    final myWantsToLearn = {for (final skill in me?.wantsToLearn ?? <String>[]) skill.toLowerCase()};
    final skillTheyTeach = (profile?.canTeach ?? <String>[])
        .where((skill) => myWantsToLearn.contains(skill.toLowerCase()))
        .firstOrNull;

    final starters = starterMessages(
      displayName: otherUser.displayName,
      sharedInterests: sharedInterests,
      sharedField: sameField ? theirs.fieldOfStudy.name : null,
      sharedUniversity: sameUniversity ? theirs.university.name : null,
      skillTheyTeach: skillTheyTeach,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Center(child: UserAvatar(name: otherUser.displayName, url: otherUser.avatarUrl, radius: 40)),
        const SizedBox(height: 12),
        Text(otherUser.displayName, textAlign: TextAlign.center, style: theme.textTheme.titleLarge),
        if (theirs != null) ...[
          const SizedBox(height: 2),
          Text(
            '${theirs.degreeLevel.label} · ${theirs.fieldOfStudy.name}\n${theirs.university.name}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
        if (sameUniversity || sameField || sharedInterests.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'You have in common',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (sameUniversity)
                _CommonTag(
                  label: theirs.university.name,
                  background: AppColors.mintContainer,
                  foreground: AppColors.onMintContainer,
                ),
              if (sameField)
                _CommonTag(
                  label: theirs.fieldOfStudy.name,
                  background: scheme.primaryContainer,
                  foreground: scheme.onPrimaryContainer,
                ),
              for (final interest in sharedInterests)
                _CommonTag(label: '♥ $interest', background: AppColors.sun, foreground: AppColors.ink),
            ],
          ),
        ],
        const SizedBox(height: 28),
        Text(
          'Break the ice',
          textAlign: TextAlign.center,
          style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 8),
        for (final starter in starters)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onStarter(starter),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                alignment: Alignment.centerLeft,
                textStyle: theme.textTheme.bodyLarge,
              ),
              child: Text(starter),
            ),
          ),
      ],
    );
  }
}

class _CommonTag extends StatelessWidget {
  const _CommonTag({required this.label, required this.background, required this.foreground});

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: foreground)),
    );
  }
}
