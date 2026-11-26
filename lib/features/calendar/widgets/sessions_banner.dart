import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../core/utils/time_format.dart';
import '../calendar_providers.dart';
import '../../../core/utils/date_format.dart';

/// A slim strip above a chat's messages announcing its next study session. Hidden when there is none.
class SessionsBanner extends ConsumerWidget {
  const SessionsBanner({super.key, required this.conversationId});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(conversationSessionsProvider(conversationId)).value;

    if (sessions == null || sessions.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final next = sessions.first;
    final more = sessions.length - 1;

    return Material(
      color: theme.colorScheme.primaryContainer,
      child: InkWell(
        onTap: () => context.push('/chats/$conversationId/sessions'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(Icons.event_rounded, size: 20, color: AppColors.irisDeep),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: next.title,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      TextSpan(text: '  ${formatShortDate(next.startsAt)}, ${formatTime(next.startsAt)}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                ),
              ),
              if (more > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('+$more', style: theme.textTheme.labelLarge?.copyWith(color: AppColors.irisDeep)),
                ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.irisDeep),
            ],
          ),
        ),
      ),
    );
  }
}
