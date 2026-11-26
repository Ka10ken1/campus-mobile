import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date_format.dart';
import '../calendar_providers.dart';
import '../data/models.dart';
import 'week_strip.dart';

const monthRowHeight = 48.0;

/// How many week rows the grid of [month] needs: four to six.
int monthRows(DateTime month) {
  final offset = DateTime(month.year, month.month).weekday - 1;
  final days = DateTime(month.year, month.month + 1, 0).day;

  return (offset + days + 6) ~/ 7;
}

class MonthPage extends ConsumerWidget {
  const MonthPage({super.key, required this.month, required this.selected, required this.today, required this.onSelect});

  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(calendarMonthProvider(DateTime(month.year, month.month))).value ?? const <CalendarEvent>[];
    final firstCell = startOfWeek(DateTime(month.year, month.month));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          for (var row = 0; row < monthRows(month); row++)
            SizedBox(
              height: monthRowHeight,
              child: Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: MonthCell(
                        date: addDays(firstCell, row * 7 + column),
                        inMonth: addDays(firstCell, row * 7 + column).month == month.month,
                        selected: isSameDay(addDays(firstCell, row * 7 + column), selected),
                        isToday: isSameDay(addDays(firstCell, row * 7 + column), today),
                        events: events.where((x) => x.overlapsDay(addDays(firstCell, row * 7 + column))).toList(),
                        onTap: () => onSelect(addDays(firstCell, row * 7 + column)),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class MonthCell extends StatelessWidget {
  const MonthCell({
    super.key,
    required this.date,
    required this.inMonth,
    required this.selected,
    required this.isToday,
    required this.events,
    required this.onTap,
  });

  final DateTime date;
  final bool inMonth;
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.ink : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: isToday && !selected ? AppColors.iris : Colors.transparent, width: 2),
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected || isToday ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? Colors.white
                      : inMonth
                      ? AppColors.ink
                      : scheme.onSurfaceVariant.withValues(alpha: 0.45),
                ),
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              height: 5,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasSession) EventDot(color: AppColors.iris.withValues(alpha: inMonth ? 1 : 0.4), size: 5),
                  if (hasSession && hasPersonal) const SizedBox(width: 3),
                  if (hasPersonal) EventDot(color: AppColors.mint.withValues(alpha: inMonth ? 1 : 0.4), size: 5),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
