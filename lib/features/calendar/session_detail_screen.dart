import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:add_2_calendar/add_2_calendar.dart' as device;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_exception.dart';
import '../../core/async_action.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/skeleton.dart';
import '../auth/session_controller.dart';
import '../chat/chat_providers.dart';
import 'calendar_providers.dart';
import 'date_format.dart';
import 'models.dart';
import 'widgets.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId, this.preview});

  final String sessionId;

  /// The session as a list showed it; it's shown in full until the fresh copy arrives.
  final StudySession? preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(studySessionProvider(sessionId));
    final preview = this.preview;

    // With a preview the same screen just updates in place when the fresh copy arrives.
    if (preview != null && !async.hasError) return _SessionDetail(session: async.value ?? preview);

    return AsyncSwitcher(
      value: async,
      data: (session) => _SessionDetail(session: session),
      loading: () => const _SessionLoading(),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(ApiException.from(error).message, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => ref.invalidate(studySessionProvider(sessionId)),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionDetail extends ConsumerStatefulWidget {
  const _SessionDetail({required this.session});

  final StudySession session;

  @override
  ConsumerState<_SessionDetail> createState() => _SessionDetailState();
}

class _SessionDetailState extends ConsumerState<_SessionDetail> with AsyncActionState<_SessionDetail> {
  StudySession get session => widget.session;

  Future<void> _respond(RsvpStatus status) async {
    if (status == session.myStatus) return;

    await runAction(() async {
      await ref.read(calendarRepositoryProvider).respond(session.id, status);

      refreshCalendar(ref);
    });
  }

  Future<void> _cancel() async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Cancel this session?',
      message: 'It disappears from everyone\'s calendar. People in the chat can still see it was canceled.',
      confirmLabel: 'Cancel session',
    );

    if (!confirmed) return;

    await runAction(() async {
      await ref.read(calendarRepositoryProvider).cancelSession(session.id);

      refreshCalendar(ref);
    });
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: session.onlineUrl!));

    if (mounted) showInfoSnack(context, 'Link copied');
  }

  Future<void> _openLink() async {
    final uri = Uri.tryParse(session.onlineUrl ?? '');
    var opened = false;

    // The API only stores https links; check again so nothing else is ever launched from a chat.
    if (uri != null && uri.scheme == 'https') {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }

    if (!opened && mounted) showInfoSnack(context, "Couldn't open the link. You can copy it instead.");
  }

  Future<void> _addToCalendar() async {
    var added = false;

    try {
      added = await device.Add2Calendar.addEvent2Cal(
        device.Event(
          title: session.title,
          description: 'Study session planned on Campus',
          location: session.place,
          startDate: session.startsAt,
          endDate: session.endsAt,
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Add to calendar failed: $e');
      added = false;
    }

    if (!added && mounted) showInfoSnack(context, "Couldn't open your calendar.");
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/plan');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final myId = ref.watch(sessionProvider).value?.id;
    // Invited people may not be in the chat, and can't open it.
    final inChat = ref.watch(conversationsProvider).value?.any((x) => x.id == session.conversationId) ?? false;
    final now = DateTime.now();
    final canceled = session.isCanceled;
    final ended = !canceled && session.endsAt.isBefore(now);
    final live = !canceled && !session.startsAt.isAfter(now) && !ended;
    final isCreator = session.createdById == myId;
    final canManage = isCreator && !canceled && !ended;
    final onPrimary = scheme.onPrimary;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          HeroHeader(
            padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 4, 8, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: Icon(Icons.arrow_back_rounded, color: onPrimary),
                      onPressed: _back,
                    ),
                    const Spacer(),
                    if (canManage)
                      PopupMenuButton<void>(
                        icon: Icon(Icons.more_vert_rounded, color: onPrimary),
                        itemBuilder: (_) => [
                          menuItem(
                            icon: Icons.edit_outlined,
                            label: 'Edit session',
                            onTap: () => context.push('/plan/session/${session.id}/edit'),
                          ),
                          menuItem(
                            icon: Icons.event_busy_outlined,
                            label: 'Cancel session',
                            destructive: true,
                            onTap: _cancel,
                          ),
                        ],
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const InfoChip(label: 'Study session', background: AppColors.sun, foreground: AppColors.ink),
                          if (live) ...[
                            const SizedBox(width: 8),
                            const InfoChip(
                              label: 'Happening now',
                              background: AppColors.coral,
                              foreground: Colors.white,
                            ),
                          ],
                          if (canceled) ...[
                            const SizedBox(width: 8),
                            const InfoChip(label: 'Canceled', background: Colors.white, foreground: AppColors.danger),
                          ],
                          if (ended) ...[
                            const SizedBox(width: 8),
                            InfoChip(label: 'Ended', background: Colors.white, foreground: scheme.onSurfaceVariant),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        session.title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: onPrimary,
                          decoration: canceled ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${formatLongDate(session.startsAt)} · ${formatTimeRange(session.startsAt, session.endsAt)}',
                        style: theme.textTheme.bodyLarge?.copyWith(color: onPrimary.withValues(alpha: 0.9)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            IconBadge(
                              icon: session.isOnline ? Icons.videocam_outlined : Icons.place_outlined,
                              background: scheme.primaryContainer,
                              foreground: scheme.onPrimaryContainer,
                              size: 44,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    session.isOnline ? 'Online' : 'Where',
                                    style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                                  ),
                                  Text(
                                    session.place,
                                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                            if (session.onlineUrl != null)
                              IconButton(
                                tooltip: 'Copy link',
                                icon: const Icon(Icons.copy_rounded),
                                onPressed: _copyLink,
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (!canceled && !ended) ...[
                      const SizedBox(height: 12),
                      if (session.onlineUrl != null) ...[
                        FilledButton.icon(
                          onPressed: _openLink,
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('Open meeting link'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      OutlinedButton.icon(
                        onPressed: _addToCalendar,
                        icon: const Icon(Icons.event_available_outlined),
                        label: const Text('Add to my calendar'),
                      ),
                      const SizedBox(height: 24),
                      Text('Are you in?', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      RsvpSelector(current: session.myStatus, onChanged: _respond, busy: busy),
                      if (session.myStatus == RsvpStatus.going || session.myStatus == RsvpStatus.maybe) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(Icons.event_available_outlined, size: 16, color: scheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Text(
                              'Saved in your calendar',
                              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ],
                    ],
                    if (error != null) ...[const SizedBox(height: 16), ErrorBanner(message: error!)],
                    const SizedBox(height: 28),
                    for (final status in RsvpStatus.values)
                      if (session.withStatus(status).isNotEmpty) ...[
                        _PeopleSection(status: status, people: session.withStatus(status), myId: myId),
                        const SizedBox(height: 20),
                      ],
                    if (session.participants.isEmpty)
                      Text(
                        'No responses yet.',
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    if (inChat) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/chats/${session.conversationId}'),
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Open chat'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeopleSection extends StatelessWidget {
  const _PeopleSection({required this.status, required this.people, required this.myId});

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

class _SessionLoading extends StatelessWidget {
  const _SessionLoading();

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
