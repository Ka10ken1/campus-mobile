import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/time_format.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/status_view.dart';
import '../calendar_providers.dart';
import '../data/models.dart';

class DayAgenda extends ConsumerWidget {
  const DayAgenda({super.key, required this.day, required this.onOpen, required this.onAdd});

  final DateTime day;
  final ValueChanged<CalendarEvent> onOpen;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weekStart = startOfWeek(day);
    final async = ref.watch(calendarEventsProvider(weekStart));
    final now = DateTime.now();

    Future<void> refresh() async {
      ref.invalidate(calendarEventsProvider(weekStart));
      await ref.read(calendarEventsProvider(weekStart).future).catchError((_) => <CalendarEvent>[]);
    }

    if (async.isLoading && !async.hasValue) {
      return const SkeletonCards(count: 5, height: 76);
    }

    if (async.hasError && !async.hasValue) {
      return ErrorRetryView.fromError(async.error!, onRetry: refresh);
    }

    final events = async.requireValue.where((x) => x.overlapsDay(day)).toList();
    final nextUpcoming = isSameDay(day, now)
        ? events.where((x) => !x.isAllDay && x.startsAt.isAfter(now)).firstOrNull
        : null;

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          Row(
            children: [
              Expanded(child: Text(formatLongDate(day), style: theme.textTheme.titleLarge)),
              if (events.isNotEmpty)
                Text(
                  events.length == 1 ? '1 event' : '${events.length} events',
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (events.isEmpty)
            EmptyDay(isToday: isSameDay(day, now), onAdd: onAdd)
          else
            for (final event in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AgendaTile(event: event, now: now, isNext: event == nextUpcoming, onTap: () => onOpen(event)),
              ),
        ],
      ),
    );
  }
}

/// The whole week as one list: a header per day, empty days collapsed into a thin "Free" row.
class WeekAgenda extends ConsumerStatefulWidget {
  const WeekAgenda({
    super.key,
    required this.weekStart,
    required this.selected,
    required this.today,
    required this.onOpenDay,
    required this.onOpen,
    required this.onAdd,
  });

  final DateTime weekStart;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<CalendarEvent> onOpen;
  final VoidCallback onAdd;

  @override
  ConsumerState<WeekAgenda> createState() => _WeekAgendaState();
}

class WeekAgendaDay extends StatelessWidget {
  const WeekAgendaDay({
    super.key,
    required this.day,
    required this.isToday,
    required this.events,
    required this.now,
    required this.onOpenDay,
    required this.onOpen,
  });

  final DateTime day;
  final bool isToday;
  final List<CalendarEvent> events;
  final DateTime now;
  final VoidCallback onOpenDay;
  final ValueChanged<CalendarEvent> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final nextUpcoming = isToday ? events.where((x) => !x.isAllDay && x.startsAt.isAfter(now)).firstOrNull : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            label: 'Open ${formatLongDate(day)}',
            excludeSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onOpenDay,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isToday ? AppColors.iris : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${weekdayName(day)} ${day.day}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isToday
                                ? Colors.white
                                : events.isEmpty
                                ? scheme.onSurfaceVariant
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        events.isEmpty ? 'Free' : (events.length == 1 ? '1 event' : '${events.length} events'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: events.isEmpty
                            ? theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)
                            : theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ),
          for (final event in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AgendaTile(event: event, now: now, isNext: event == nextUpcoming, onTap: () => onOpen(event)),
            ),
        ],
      ),
    );
  }
}

class AgendaTile extends StatelessWidget {
  const AgendaTile({super.key, required this.event, required this.now, required this.isNext, required this.onTap});

  final CalendarEvent event;
  final DateTime now;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final session = event.isStudySession;
    final inProgress = !event.isAllDay && !event.startsAt.isAfter(now) && event.endsAt.isAfter(now);
    final startsIn = isNext ? formatStartsIn(event.startsAt, now) : null;
    final accent = session ? AppColors.iris : AppColors.mint;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 52,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: event.isAllDay
                ? Text('All day', style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatTime(event.startsAt),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        formatTime(event.endsAt),
                        style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
          ),
        ),
        Expanded(
          child: Material(
            color: session ? scheme.primaryContainer.withValues(alpha: 0.55) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: session ? Colors.transparent : scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 6, color: accent),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (session) ...[
                                  const Icon(Icons.groups_2_rounded, size: 16, color: AppColors.irisDeep),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Study session',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        color: AppColors.irisDeep,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                                const Spacer(),
                                if (inProgress)
                                  const InfoChip(label: 'Now', background: AppColors.coral, foreground: Colors.white)
                                else if (startsIn != null)
                                  InfoChip(
                                    label: startsIn,
                                    background: scheme.secondaryContainer,
                                    foreground: scheme.onSecondaryContainer,
                                  ),
                              ],
                            ),
                            if (session || inProgress || startsIn != null) const SizedBox(height: 4),
                            Text(
                              event.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            if (event.location != null) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.place_outlined, size: 15, color: scheme.onSurfaceVariant),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      event.location!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class EmptyDay extends StatelessWidget {
  const EmptyDay({super.key, required this.isToday, required this.onAdd});

  final bool isToday;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Transform.rotate(
            angle: -0.1,
            child: const IconBadge(
              icon: Icons.free_breakfast_outlined,
              background: AppColors.sun,
              foreground: AppColors.ink,
              size: 72,
            ),
          ),
          const SizedBox(height: 20),
          Text(isToday ? 'A free day' : 'Nothing planned', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Add something here, or plan a study session\nfrom one of your chats.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(onPressed: onAdd, icon: const Icon(Icons.add_rounded), label: const Text('Add event')),
        ],
      ),
    );
  }
}

class _WeekAgendaState extends ConsumerState<WeekAgenda> {
  final _dayKeys = List.generate(7, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: false));
  }

  @override
  void didUpdateWidget(WeekAgenda oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!isSameDay(oldWidget.selected, widget.selected)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  void _scrollToSelected({bool animate = true}) {
    final selected = widget.selected;
    final start = widget.weekStart;
    final index = DateTime.utc(
      selected.year,
      selected.month,
      selected.day,
    ).difference(DateTime.utc(start.year, start.month, start.day)).inDays.clamp(0, 6);
    final context = _dayKeys[index].currentContext;

    if (context == null || !context.mounted) return;

    Scrollable.ensureVisible(
      context,
      duration: animate ? const Duration(milliseconds: 280) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(calendarEventsProvider(widget.weekStart));
    final now = DateTime.now();

    Future<void> refresh() async {
      ref.invalidate(calendarEventsProvider(widget.weekStart));
      await ref.read(calendarEventsProvider(widget.weekStart).future).catchError((_) => <CalendarEvent>[]);
    }

    if (async.isLoading && !async.hasValue) {
      return const SkeletonCards(count: 5, height: 76);
    }

    if (async.hasError && !async.hasValue) {
      return ErrorRetryView.fromError(async.error!, onRetry: refresh);
    }

    final events = async.requireValue;
    final days = [for (var i = 0; i < 7; i++) addDays(widget.weekStart, i)];
    final weekIsEmpty = days.every((day) => !events.any((x) => x.overlapsDay(day)));

    return RefreshIndicator(
      onRefresh: refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        child: weekIsEmpty
            ? EmptyDay(isToday: false, onAdd: widget.onAdd)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 7; i++)
                    WeekAgendaDay(
                      key: _dayKeys[i],
                      day: days[i],
                      isToday: isSameDay(days[i], widget.today),
                      events: events.where((x) => x.overlapsDay(days[i])).toList(),
                      now: now,
                      onOpenDay: () => widget.onOpenDay(days[i]),
                      onOpen: widget.onOpen,
                    ),
                ],
              ),
      ),
    );
  }
}
