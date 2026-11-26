import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_format.dart';
import '../../../core/utils/time_format.dart';
import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../shared/widgets/feedback.dart';
import '../../../shared/widgets/pick_tile.dart';
import '../../../shared/widgets/picker_field.dart';
import '../calendar_providers.dart';
import '../data/models.dart';
import '../reminders.dart';

/// Opens the form for a new event on [day], or for [event] when editing. Returns true if something changed.
Future<bool?> showEventFormSheet(BuildContext context, {required DateTime day, CalendarEvent? event}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _EventForm(day: day, event: event),
  );
}

class _EventForm extends ConsumerStatefulWidget {
  const _EventForm({required this.day, this.event});

  final DateTime day;
  final CalendarEvent? event;

  @override
  ConsumerState<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends ConsumerState<_EventForm> with AsyncActionState<_EventForm> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _notes;
  late DateTime _start;
  late DateTime _end;
  late bool _allDay;
  int? _reminder;

  bool get _editing => widget.event != null;

  @override
  void initState() {
    super.initState();

    final event = widget.event;
    final now = DateTime.now();
    final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
    final defaultStart = isSameDay(widget.day, now)
        ? nextHour
        : DateTime(widget.day.year, widget.day.month, widget.day.day, 9);

    _title = TextEditingController(text: event?.title);
    _location = TextEditingController(text: event?.location);
    _notes = TextEditingController(text: event?.notes);
    _start = event?.startsAt ?? defaultStart;
    _end = event?.endsAt ?? defaultStart.add(const Duration(hours: 1));
    _allDay = event?.isAllDay ?? false;
    _reminder = event?.reminderMinutesBefore;
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  // For all-day events the end is stored as the next midnight, but shown as the last day itself.
  DateTime get _shownEndDate => _allDay ? addDays(dateOnly(_end), -1) : _end;

  Future<DateTime?> _pickDate(DateTime initial) {
    return showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime(2100));
  }

  Future<TimeOfDay?> _pickTime(DateTime initial) {
    return showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
  }

  Future<void> _changeStartDate() async {
    final picked = await _pickDate(_start);

    if (picked == null) return;

    final length = _end.difference(_start);
    final days = length.inHours ~/ 24;

    setState(() {
      _start = DateTime(picked.year, picked.month, picked.day, _start.hour, _start.minute);
      _end = _allDay ? addDays(_start, days < 1 ? 1 : days) : _start.add(length);
    });
  }

  Future<void> _changeStartTime() async {
    final picked = await _pickTime(_start);

    if (picked == null) return;

    final length = _end.difference(_start);

    setState(() {
      _start = DateTime(_start.year, _start.month, _start.day, picked.hour, picked.minute);
      // Moving the start carries the end with it, so the event keeps its length.
      _end = _start.add(length);
    });
  }

  Future<void> _changeEndDate() async {
    final picked = await _pickDate(_shownEndDate);

    if (picked == null) return;

    setState(() {
      _end = _allDay
          ? DateTime(picked.year, picked.month, picked.day + 1)
          : DateTime(picked.year, picked.month, picked.day, _end.hour, _end.minute);
    });
  }

  Future<void> _changeEndTime() async {
    final picked = await _pickTime(_end);

    if (picked == null) return;

    setState(() => _end = DateTime(_end.year, _end.month, _end.day, picked.hour, picked.minute));
  }

  void _toggleAllDay(bool value) {
    setState(() {
      _allDay = value;
      // Reminders count from midnight for all-day events, so switch to the matching default.
      if (_reminder != null) _reminder = value ? allDayReminderPresets.first : 15;

      if (value) {
        _start = dateOnly(_start);
        _end = addDays(dateOnly(_end.isAfter(_start) ? _end : _start), 1);
        // A timed event ending on a later day keeps those days; one within a day becomes a single day.
        if (_end.difference(_start).inHours < 24) _end = addDays(_start, 1);
      } else {
        _start = DateTime(_start.year, _start.month, _start.day, 9);
        _end = _start.add(const Duration(hours: 1));
      }
    });
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final repository = ref.read(calendarRepositoryProvider);
    final location = _location.text.trim().isEmpty ? null : _location.text.trim();
    final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();

    if (_editing) {
      await repository.updateEvent(
        widget.event!.id,
        title: title,
        notes: notes,
        location: location,
        startsAt: _start,
        endsAt: _end,
        isAllDay: _allDay,
        reminderMinutesBefore: _reminder,
      );
    } else {
      await repository.createEvent(
        title: title,
        notes: notes,
        location: location,
        startsAt: _start,
        endsAt: _end,
        isAllDay: _allDay,
        reminderMinutesBefore: _reminder,
      );
    }

    refreshCalendar(ref);

    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      showError('Give the event a title.');
      return;
    }

    if (!_end.isAfter(_start)) {
      showError('The end has to be after the start.');
      return;
    }

    await runAction(_save);
  }

  Future<void> _delete() async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Delete event?',
      message: '"${widget.event!.title}" will be removed from your calendar.',
      confirmLabel: 'Delete',
    );

    if (!confirmed) return;

    await runAction(() async {
      await ref.read(calendarRepositoryProvider).deleteEvent(widget.event!.id);

      refreshCalendar(ref);

      if (mounted) Navigator.pop(context, true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(_editing ? 'Edit event' : 'New event', style: theme.textTheme.titleLarge)),
                if (_editing)
                  IconButton(
                    tooltip: 'Delete event',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: busy ? null : _delete,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              autofocus: !_editing,
              maxLength: 200,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                counterText: '',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('All day', style: TextStyle(fontWeight: FontWeight.w700)),
              value: _allDay,
              onChanged: busy ? null : _toggleAllDay,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PickTile(
                    icon: Icons.calendar_today_outlined,
                    label: 'Starts',
                    value: formatShortDate(_start),
                    onTap: busy ? null : _changeStartDate,
                  ),
                ),
                if (!_allDay) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: PickTile(
                      icon: Icons.schedule_rounded,
                      label: 'At',
                      value: formatTime(_start),
                      onTap: busy ? null : _changeStartTime,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: PickTile(
                    icon: Icons.event_available_outlined,
                    label: 'Ends',
                    value: formatShortDate(_shownEndDate),
                    onTap: busy ? null : _changeEndDate,
                  ),
                ),
                if (!_allDay) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: PickTile(
                      icon: Icons.schedule_rounded,
                      label: 'At',
                      value: formatTime(_end),
                      onTap: busy ? null : _changeEndTime,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            PickerField<int>(
              label: 'Reminder',
              icon: Icons.notifications_none_rounded,
              anyLabel: 'No reminder',
              value: _reminder,
              valueLabel: _reminder == null ? null : formatReminder(_reminder!, allDay: _allDay),
              enabled: !busy,
              options: [
                for (final minutes in {...(_allDay ? allDayReminderPresets : reminderPresets), ?_reminder})
                  PickerOption(value: minutes, label: formatReminder(minutes, allDay: _allDay)),
              ],
              onChanged: (value) => setState(() => _reminder = value),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _location,
              maxLength: 500,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Location (optional)',
                counterText: '',
                prefixIcon: Icon(Icons.place_outlined),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notes,
              maxLength: 2000,
              minLines: 2,
              maxLines: 4,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notes (optional)', counterText: ''),
            ),
            if (error != null) ...[const SizedBox(height: 14), ErrorBanner(message: error!)],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy ? const ButtonSpinner() : Text(_editing ? 'Save changes' : 'Add to calendar'),
            ),
          ],
        ),
      ),
    );
  }
}
