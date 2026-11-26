import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../core/utils/time_format.dart';
import '../calendar_providers.dart';
import '../../../core/utils/date_format.dart';
import '../data/models.dart';

/// Study sessions I've been invited to and haven't answered, shown at the top of Plan. Hidden when there are none.
class InvitationsSection extends ConsumerWidget {
  const InvitationsSection({super.key});

  // More than this many get a "+N more" line; the rest are one tap away on the session pages.
  static const _shown = 2;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitations = ref.watch(sessionInvitationsProvider).value;

    if (invitations == null || invitations.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final more = invitations.length - _shown;

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Icon(Icons.mail_rounded, size: 18, color: AppColors.irisDeep),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    invitations.length == 1 ? '1 invitation' : '${invitations.length} invitations',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final session in invitations.take(_shown)) _InvitationRow(key: ValueKey(session.id), session: session),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 2, 8, 8),
              child: Text(
                '+$more more',
                style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer),
              ),
            ),
        ],
      ),
    );
  }
}

class _InvitationRow extends ConsumerStatefulWidget {
  const _InvitationRow({super.key, required this.session});

  final StudySession session;

  @override
  ConsumerState<_InvitationRow> createState() => _InvitationRowState();
}

class _InvitationRowState extends ConsumerState<_InvitationRow> {
  var _busy = false;

  Future<void> _respond(RsvpStatus status) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      await ref.read(calendarRepositoryProvider).respond(widget.session.id, status);

      refreshCalendar(ref);

      if (mounted) {
        showInfoSnack(
          context,
          status == RsvpStatus.going ? 'See you there! Added to your Plan.' : 'Invitation declined',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showInfoSnack(context, ApiException.from(e).message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = widget.session;
    final host = session.participants.where((x) => x.userId == session.createdById).firstOrNull?.displayName;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => context.push('/plan/session/${session.id}', extra: session),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    [
                      '${formatShortDate(session.startsAt)}, ${formatTime(session.startsAt)}',
                      if (host != null) 'from $host',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ),
        ),
        FilledButton(
          onPressed: _busy ? null : () => _respond(RsvpStatus.going),
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 40),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            backgroundColor: AppColors.ink,
          ),
          child: const Text('Going'),
        ),
        IconButton(
          tooltip: 'Decline',
          onPressed: _busy ? null : () => _respond(RsvpStatus.declined),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}
