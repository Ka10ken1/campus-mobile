import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../shared/widgets/feedback.dart';
import '../data/models.dart';
import '../widgets/agenda.dart';
import '../widgets/event_form_sheet.dart';
import '../widgets/invitations_section.dart';
import '../widgets/month_grid.dart';
import '../widgets/week_strip.dart';

// The week strip and the month grid are endless PageViews; this page is the current week or month.
const _centerPage = 5000;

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
        // Every tab stays alive in the shell, so a shared default hero tag would clash on the next push.
        heroTag: null,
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
                      const WeekdayLabels(),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOut,
                        height: monthRows(_selected) * monthRowHeight,
                        child: PageView.builder(
                          controller: _monthPages,
                          onPageChanged: _onMonthPageChanged,
                          itemBuilder: (context, page) => MonthPage(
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
                          itemBuilder: (context, page) => WeekStrip(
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
                  ? WeekAgenda(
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
                  : DayAgenda(day: _selected, onOpen: _openEvent, onAdd: _addEvent),
            ),
          ],
        ),
      ),
    );
  }
}
