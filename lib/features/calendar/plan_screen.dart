import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api_exception.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/skeleton.dart';
import '../chat/time_format.dart';
import 'calendar_providers.dart';
import 'date_format.dart';
import 'event_form_sheet.dart';
import 'invitations_section.dart';
import 'models.dart';

// The week strip and the month grid are endless PageViews; this page is the current week or month.
const _centerPage = 5000;

const _monthRowHeight = 48.0;
const _viewPreferenceKey = 'plan_view';

enum _PlanView { day, week, month }

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  late PageController _pages;
  late PageController _monthPages;
  late final DateTime _anchorWeek;
  late final DateTime _anchorMonth;
  late DateTime _selected;
  // Set while the month grid animates to a tapped day in another month, so landing there selects that day.
  DateTime? _pendingSelection;
  var _view = _PlanView.day;
  Timer? _clock;

  @override
  void initState() {
    super.initState();

    final today = dateOnly(DateTime.now());

    _selected = today;
    _anchorWeek = startOfWeek(today);
    _anchorMonth = DateTime(today.year, today.month);
    _pages = PageController(initialPage: _centerPage);
    _monthPages = PageController(initialPage: _centerPage);
    // Keeps "Now" and "in 20 min" fresh while the screen stays open.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    _restoreView();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _pages.dispose();
    _monthPages.dispose();
    super.dispose();
  }

  Future<void> _restoreView() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_viewPreferenceKey);
      final view = _PlanView.values.where((x) => x.name == saved).firstOrNull;

      if (view != null && mounted) _setView(view, save: false);
    } catch (_) {
      // Without saved preferences the screen just opens on the day view.
    }
  }

  Future<void> _saveView(_PlanView view) async {
    try {
      await (await SharedPreferences.getInstance()).setString(_viewPreferenceKey, view.name);
    } catch (_) {
      // Not being able to remember the choice isn't worth bothering the user about.
    }
  }

  void _setView(_PlanView view, {bool save = true}) {
    if (view == _view) return;

    final old = [_pages, _monthPages];

    setState(() {
      _view = view;
      // Fresh controllers open on the page of the selected day, whichever view comes next.
      _pages = PageController(initialPage: _pageForDate(_selected));
      _monthPages = PageController(initialPage: _monthPageForDate(_selected));
    });

    // The old controllers are still attached until this frame has been built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in old) {
        controller.dispose();
      }
    });

    if (save) _saveView(view);
  }

  DateTime _weekForPage(int page) => addDays(_anchorWeek, (page - _centerPage) * 7);

  int _pageForDate(DateTime date) {
    final week = startOfWeek(date);

    // Both as UTC, so a daylight-saving change can't make the gap a fraction of a day.
    return _centerPage +
        DateTime.utc(
              week.year,
              week.month,
              week.day,
            ).difference(DateTime.utc(_anchorWeek.year, _anchorWeek.month, _anchorWeek.day)).inDays ~/
            7;
  }

  DateTime _monthForPage(int page) => DateTime(_anchorMonth.year, _anchorMonth.month + (page - _centerPage));

  int _monthPageForDate(DateTime date) =>
      _centerPage + (date.year - _anchorMonth.year) * 12 + date.month - _anchorMonth.month;

  void _select(DateTime date) => setState(() => _selected = dateOnly(date));

  void _goTo(DateTime date) {
    if (_view == _PlanView.month) {
      _selectInMonth(date);
      return;
    }

    _select(date);

    if (_pages.hasClients) {
      _pages.animateToPage(_pageForDate(date), duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    }
  }

  void _selectInMonth(DateTime date) {
    final target = dateOnly(date);
    final page = _monthPageForDate(target);

    if (page == _monthPageForDate(_selected) || !_monthPages.hasClients) {
      _select(target);
      return;
    }

    _pendingSelection = target;
    _monthPages.animateToPage(page, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
  }

  void _onPageChanged(int page) {
    // Swiping to another week keeps the same weekday selected.
    setState(() => _selected = addDays(_weekForPage(page), _selected.weekday - 1));
  }

  void _onMonthPageChanged(int page) {
    final month = _monthForPage(page);
    final pending = _pendingSelection;

    _pendingSelection = null;

    // Swiping to another month keeps the same day number, or the last day of a shorter month.
    final lastDay = DateTime(month.year, month.month + 1, 0).day;

    setState(
      () => _selected = pending ?? DateTime(month.year, month.month, _selected.day > lastDay ? lastDay : _selected.day),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) _goTo(picked);
  }

  Future<void> _addEvent() async {
    final added = await showEventFormSheet(context, day: _selected);

    if (added == true && mounted) showInfoSnack(context, 'Added to your calendar');
  }

  Future<void> _openEvent(CalendarEvent event) async {
    if (event.isStudySession) {
      await context.push('/plan/session/${event.studySessionId}');
      return;
    }

    await showEventFormSheet(context, day: _selected, event: event);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final today = dateOnly(DateTime.now());

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addEvent,
        backgroundColor: AppColors.ink,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add event', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Capped so the agenda below always keeps room; on small screens with large text this part scrolls.
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _pickDate,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Calendar', style: theme.textTheme.headlineMedium),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '${monthName(_selected)} ${_selected.year}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyLarge?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Icon(Icons.keyboard_arrow_down_rounded, color: scheme.onSurfaceVariant),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: isSameDay(_selected, today)
                                ? const SizedBox.shrink()
                                : ActionChip(
                                    key: const ValueKey('today'),
                                    avatar: const Icon(Icons.today_rounded, size: 18),
                                    label: const Text('Today'),
                                    onPressed: () => _goTo(today),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: SegmentedButton<_PlanView>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(visualDensity: VisualDensity.compact),
                        segments: const [
                          ButtonSegment(
                            value: _PlanView.day,
                            icon: Icon(Icons.view_day_outlined, size: 18),
                            label: Text('Day'),
                          ),
                          ButtonSegment(
                            value: _PlanView.week,
                            icon: Icon(Icons.view_week_outlined, size: 18),
                            label: Text('Week'),
                          ),
                          ButtonSegment(
                            value: _PlanView.month,
                            icon: Icon(Icons.calendar_view_month_outlined, size: 18),
                            label: Text('Month'),
                          ),
                        ],
                        selected: {_view},
                        onSelectionChanged: (value) => _setView(value.first),
                      ),
                    ),
                    const InvitationsSection(),
                    if (_view == _PlanView.month) ...[
                      const _WeekdayLabels(),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        height: monthRows(_selected) * _monthRowHeight,
                        child: PageView.builder(
                          controller: _monthPages,
                          onPageChanged: _onMonthPageChanged,
                          itemBuilder: (context, page) => _MonthPage(
                            month: _monthForPage(page),
                            selected: _selected,
                            today: today,
                            onSelect: _selectInMonth,
                          ),
                        ),
                      ),
                    ] else
                      SizedBox(
                        // Grows with the system text size, so the day cells never outgrow the strip.
                        height: 52 + MediaQuery.textScalerOf(context).scale(40),
                        child: PageView.builder(
                          controller: _pages,
                          onPageChanged: _onPageChanged,
                          itemBuilder: (context, page) => _WeekStrip(
                            weekStart: _weekForPage(page),
                            selected: _selected,
                            today: today,
                            onSelect: _select,
                          ),
                        ),
                      ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _view == _PlanView.week
                  ? _WeekAgenda(
                      weekStart: startOfWeek(_selected),
                      selected: _selected,
                      today: today,
                      onOpenDay: (date) {
                        _selected = dateOnly(date);
                        _setView(_PlanView.day);
                      },
                      onOpen: _openEvent,
                      onAdd: _addEvent,
                    )
                  : _Agenda(day: _selected, onOpen: _openEvent, onAdd: _addEvent),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekStrip extends ConsumerWidget {
  const _WeekStrip({required this.weekStart, required this.selected, required this.today, required this.onSelect});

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
              child: _DayCell(
                date: addDays(weekStart, i),
                selected: isSameDay(addDays(weekStart, i), selected),
                isToday: isSameDay(addDays(weekStart, i), today),
                events: events.where((x) => _overlapsDay(x, addDays(weekStart, i))).toList(),
                onTap: () => onSelect(addDays(weekStart, i)),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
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
                        if (hasSession) _Dot(color: selected ? AppColors.sun : AppColors.iris),
                        if (hasSession && hasPersonal) const SizedBox(width: 3),
                        if (hasPersonal) _Dot(color: selected ? AppColors.mintContainer : AppColors.mint),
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

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// How many week rows the grid of [month] needs: four to six.
int monthRows(DateTime month) {
  final offset = DateTime(month.year, month.month).weekday - 1;
  final days = DateTime(month.year, month.month + 1, 0).day;

  return (offset + days + 6) ~/ 7;
}

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels();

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

class _MonthPage extends ConsumerWidget {
  const _MonthPage({required this.month, required this.selected, required this.today, required this.onSelect});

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
              height: _monthRowHeight,
              child: Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: _MonthCell(
                        date: addDays(firstCell, row * 7 + column),
                        inMonth: addDays(firstCell, row * 7 + column).month == month.month,
                        selected: isSameDay(addDays(firstCell, row * 7 + column), selected),
                        isToday: isSameDay(addDays(firstCell, row * 7 + column), today),
                        events: events.where((x) => _overlapsDay(x, addDays(firstCell, row * 7 + column))).toList(),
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

class _MonthCell extends StatelessWidget {
  const _MonthCell({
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
                  if (hasSession) _Dot(color: AppColors.iris.withValues(alpha: inMonth ? 1 : 0.4), size: 5),
                  if (hasSession && hasPersonal) const SizedBox(width: 3),
                  if (hasPersonal) _Dot(color: AppColors.mint.withValues(alpha: inMonth ? 1 : 0.4), size: 5),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool _overlapsDay(CalendarEvent event, DateTime day) {
  final start = dateOnly(day);
  final end = addDays(start, 1);

  return event.startsAt.isBefore(end) && event.endsAt.isAfter(start);
}

class _Agenda extends ConsumerWidget {
  const _Agenda({required this.day, required this.onOpen, required this.onAdd});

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
      return _AgendaError(message: ApiException.from(async.error!).message, onRetry: refresh);
    }

    final events = async.requireValue.where((x) => _overlapsDay(x, day)).toList();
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
            _EmptyDay(isToday: isSameDay(day, now), onAdd: onAdd)
          else
            for (final event in events)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _AgendaTile(event: event, now: now, isNext: event == nextUpcoming, onTap: () => onOpen(event)),
              ),
        ],
      ),
    );
  }
}

/// The whole week as one list: a header per day, empty days collapsed into a thin "Free" row.
class _WeekAgenda extends ConsumerStatefulWidget {
  const _WeekAgenda({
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
  ConsumerState<_WeekAgenda> createState() => _WeekAgendaState();
}

class _WeekAgendaState extends ConsumerState<_WeekAgenda> {
  final _dayKeys = List.generate(7, (_) => GlobalKey());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected(animate: false));
  }

  @override
  void didUpdateWidget(_WeekAgenda oldWidget) {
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
      return _AgendaError(message: ApiException.from(async.error!).message, onRetry: refresh);
    }

    final events = async.requireValue;
    final days = [for (var i = 0; i < 7; i++) addDays(widget.weekStart, i)];
    final weekIsEmpty = days.every((day) => !events.any((x) => _overlapsDay(x, day)));

    return RefreshIndicator(
      onRefresh: refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        child: weekIsEmpty
            ? _EmptyDay(isToday: false, onAdd: widget.onAdd)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < 7; i++)
                    _WeekDay(
                      key: _dayKeys[i],
                      day: days[i],
                      isToday: isSameDay(days[i], widget.today),
                      events: events.where((x) => _overlapsDay(x, days[i])).toList(),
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

class _WeekDay extends StatelessWidget {
  const _WeekDay({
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
              child: _AgendaTile(event: event, now: now, isNext: event == nextUpcoming, onTap: () => onOpen(event)),
            ),
        ],
      ),
    );
  }
}

class _AgendaTile extends StatelessWidget {
  const _AgendaTile({required this.event, required this.now, required this.isNext, required this.onTap});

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

class _EmptyDay extends StatelessWidget {
  const _EmptyDay({required this.isToday, required this.onAdd});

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

class _AgendaError extends StatelessWidget {
  const _AgendaError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
