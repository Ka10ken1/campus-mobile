import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api_exception.dart';
import '../../core/async_action.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import '../chat/time_format.dart';
import '../groups/connection_picker.dart';
import 'calendar_providers.dart';
import 'date_format.dart';
import 'models.dart';
import 'widgets.dart';

const _titleIdeas = ['Exam prep', 'Problem set', 'Group project', 'Quiet study', 'Lecture catch-up'];

const _durations = [
  Duration(minutes: 30),
  Duration(hours: 1),
  Duration(minutes: 90),
  Duration(hours: 2),
  Duration(hours: 3),
];

String _durationLabel(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes % 60;

  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '$hours h';

  return '$hours h $minutes min';
}

/// Plans a new study session in [conversationId], or edits [sessionId].
class SessionFormScreen extends ConsumerWidget {
  const SessionFormScreen({super.key, this.conversationId, this.sessionId})
    : assert(conversationId != null || sessionId != null);

  final String? conversationId;
  final String? sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = sessionId;

    if (id == null) return _SessionForm(conversationId: conversationId!);

    final async = ref.watch(studySessionProvider(id));

    return async.when(
      data: (session) => _SessionForm(conversationId: session.conversationId, session: session),
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(padding: const EdgeInsets.all(32), child: Text(ApiException.from(error).message)),
        ),
      ),
    );
  }
}

class _SessionForm extends ConsumerStatefulWidget {
  const _SessionForm({required this.conversationId, this.session});

  final String conversationId;
  final StudySession? session;

  @override
  ConsumerState<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends ConsumerState<_SessionForm> with AsyncActionState<_SessionForm> {
  late final TextEditingController _title;
  late final TextEditingController _place;
  late DateTime _start;
  late Duration _duration;
  late bool _online;
  final _invitees = <String>{};

  bool get _editing => widget.session != null;

  @override
  void initState() {
    super.initState();

    final session = widget.session;
    final now = DateTime.now();

    _title = TextEditingController(text: session?.title);
    _online = session?.isOnline ?? false;
    _place = TextEditingController(text: session == null ? null : (_online ? session.onlineUrl : session.location));
    _start = session?.startsAt ?? DateTime(now.year, now.month, now.day, now.hour + 2);
    _duration = session == null ? const Duration(hours: 2) : session.endsAt.difference(session.startsAt);
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    super.dispose();
  }

  DateTime get _end => _start.add(_duration);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (picked != null) {
      setState(() => _start = DateTime(picked.year, picked.month, picked.day, _start.hour, _start.minute));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );

    if (picked != null) {
      setState(() => _start = DateTime(_start.year, _start.month, _start.day, picked.hour, picked.minute));
    }
  }

  Future<void> _pickInvitees() async {
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _InviteSheet(initial: _invitees),
    );

    if (picked != null) {
      setState(() {
        _invitees
          ..clear()
          ..addAll(picked);
      });
    }
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    var place = _place.text.trim();

    if (title.isEmpty) return showError('Give the session a title.');
    if (place.isEmpty) return showError(_online ? 'Add the meeting link.' : 'Where will you meet?');
    if (!_start.isAfter(DateTime.now())) return showError('Pick a time in the future.');

    if (_online && !place.toLowerCase().startsWith('http')) place = 'https://$place';

    await runAction(() async {
      final repository = ref.read(calendarRepositoryProvider);
      final session = widget.session;

      final saved = session == null
          ? await repository.createSession(
              conversationId: widget.conversationId,
              title: title,
              location: _online ? null : place,
              onlineUrl: _online ? place : null,
              startsAt: _start,
              endsAt: _end,
              inviteeIds: _invitees.toList(),
            )
          : await repository.updateSession(
              session.id,
              title: title,
              location: _online ? null : place,
              onlineUrl: _online ? place : null,
              startsAt: _start,
              endsAt: _end,
            );

      refreshCalendar(ref);

      if (!mounted) return;

      if (_editing) {
        context.pop();
      } else {
        // Replaces this screen, so back from the session returns to the list.
        context.pushReplacement('/plan/session/${saved.id}');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final durations = {..._durations, _duration}.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit session' : 'Plan a session')),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: busy ? null : _submit,
                    child: busy ? const ButtonSpinner() : Text(_editing ? 'Save changes' : 'Create session'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _title,
                      maxLength: 200,
                      enabled: !busy,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'What are you studying?',
                        counterText: '',
                        prefixIcon: Icon(Icons.menu_book_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final idea in _titleIdeas)
                          ActionChip(
                            label: Text(idea),
                            onPressed: busy ? null : () => setState(() => _title.text = idea),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const SectionLabel('When'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: PickTile(
                            icon: Icons.calendar_today_outlined,
                            label: 'Date',
                            value: formatShortDate(_start),
                            onTap: busy ? null : _pickDate,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: PickTile(
                            icon: Icons.schedule_rounded,
                            label: 'Starts',
                            value: formatTime(_start),
                            onTap: busy ? null : _pickTime,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final duration in durations)
                          ChoiceChip(
                            label: Text(_durationLabel(duration)),
                            selected: _duration == duration,
                            onSelected: busy ? null : (_) => setState(() => _duration = duration),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ends at ${formatTime(_end)}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 24),
                    const SectionLabel('Where'),
                    const SizedBox(height: 10),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, icon: Icon(Icons.place_outlined), label: Text('In person')),
                        ButtonSegment(value: true, icon: Icon(Icons.videocam_outlined), label: Text('Online')),
                      ],
                      selected: {_online},
                      onSelectionChanged: busy ? null : (value) => setState(() => _online = value.first),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: ValueKey(_online),
                      controller: _place,
                      maxLength: 500,
                      enabled: !busy,
                      keyboardType: _online ? TextInputType.url : TextInputType.text,
                      textCapitalization: _online ? TextCapitalization.none : TextCapitalization.sentences,
                      autocorrect: !_online,
                      decoration: InputDecoration(
                        labelText: _online ? 'Meeting link' : 'Location',
                        hintText: _online ? 'meet.google.com/abc-defg-hij' : 'Library, 2nd floor',
                        counterText: '',
                        prefixIcon: Icon(_online ? Icons.link_rounded : Icons.place_outlined),
                      ),
                    ),
                    if (!_editing) ...[
                      const SizedBox(height: 24),
                      const SectionLabel('Invite'),
                      const SizedBox(height: 10),
                      PickTile(
                        icon: Icons.group_add_outlined,
                        label: 'People (optional)',
                        value: _invitees.isEmpty
                            ? 'Nobody yet'
                            : _invitees.length == 1
                            ? '1 person'
                            : '${_invitees.length} people',
                        onTap: busy ? null : _pickInvitees,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Invited connections get a notification, even if they are not in this chat. Everyone in the chat can still see the session.',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                    if (error != null) ...[const SizedBox(height: 16), ErrorBanner(message: error!)],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pick who to invite from my connections.
class _InviteSheet extends StatefulWidget {
  const _InviteSheet({required this.initial});

  final Set<String> initial;

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  // The API allows at most this many invitations per session.
  static const _max = 20;

  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(child: Text('Invite people', style: theme.textTheme.titleLarge)),
                Text(
                  '${_selected.length} / $_max',
                  style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              child: ConnectionPicker(
                selected: _selected,
                maxSelected: _max,
                onToggle: (id) => setState(() {
                  if (!_selected.remove(id)) _selected.add(id);
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.pop(context, _selected), child: const Text('Done')),
            ),
          ),
        ],
      ),
    );
  }
}
