import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date_format.dart';
import '../calendar_providers.dart';
import '../data/models.dart';

class WeekStrip extends ConsumerWidget {
  const WeekStrip({super.key, required this.weekStart, required this.selected, required this.today, required this.onSelect});

  final DateTime weekStart;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarEventsProvider(weekStart)).value ?? const <CalendarEvent>[];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: DayCell(
                date: addDays(weekStart, i),
                selected: isSameDay(addDays(weekStart, i), selected),
                isToday: isSameDay(addDays(weekStart, i), today),
                events: events.where((x) => x.overlapsDay(addDays(weekStart, i))).toList(),
                onTap: () => onSelect(addDays(weekStart, i)),
              ),
            ),
        ],
      ),
    );
  }
}

class DayCell extends StatelessWidget {
  const DayCell({
    super.key,
    required this.date,
    required this.selected,
    required this.isToday,
    required this.events,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final bool isToday;
  final List<CalendarEvent> events;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasSession = events.any((x) => x.isStudySession);
    final hasPersonal = events.any((x) => !x.isStudySession);

    return Semantics(
      button: true,
      selected: selected,
      label:
          '${formatLongDate(date)}${events.isEmpty
              ? ''
              : events.length == 1
              ? ', 1 event'
              : ', ${events.length} events'}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 46,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: isToday && !selected ? AppColors.iris : Colors.transparent, width: 2),
            ),
            child: FittedBox(
              // Very large system text shrinks a little instead of overflowing the fixed-height strip.
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    weekdayShort(date).toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: selected ? Colors.white70 : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${date.day}',
                    style: GoogleFonts.bricolageGrotesque(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 6,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (hasSession) EventDot(color: selected ? AppColors.sun : AppColors.iris),
                        if (hasSession && hasPersonal) const SizedBox(width: 3),
                        if (hasPersonal) EventDot(color: selected ? AppColors.mintContainer : AppColors.mint),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EventDot extends StatelessWidget {
  const EventDot({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class WeekdayLabels extends StatelessWidget {
  const WeekdayLabels({super.key});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final monday = startOfWeek(DateTime(2026, 11, 11));

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Center(
                child: Text(
                  weekdayShort(addDays(monday, i)).substring(0, 1).toUpperCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: color),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
