import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../shared/widgets/pick_tile.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../service_tier/widgets/limit_dialog.dart';
import '../data/models.dart';
import '../data/study_plans_repository.dart';
import '../formatting.dart';
import '../study_plans_providers.dart';

const _minuteOptions = [15, 30, 45, 60, 90, 120, 180];
const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class PlanFormScreen extends ConsumerWidget {
  const PlanFormScreen({super.key, this.planId});

  final String? planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = planId;

    if (id == null) return const _PlanForm();

    return ref.watch(studyPlanProvider(id)).when(
      data: (details) => _PlanForm(plan: details.plan),
      loading: () => Scaffold(appBar: AppBar(), body: const SkeletonForm(fields: 6)),
      error: (error, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(ApiException.from(error).message))),
      ),
    );
  }
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm({this.plan});

  final StudyPlan? plan;

  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> with AsyncActionState<_PlanForm> {
  late StudyPlanKind _kind;
  late final TextEditingController _title;
  late final TextEditingController _notes;
  DateTime? _examDate;
  late Set<int> _weekdays;
  late int _minutesPerDay;
  (int, int)? _reminder;

  bool get _editing => widget.plan != null;

  @override
  void initState() {
    super.initState();

    final plan = widget.plan;

    _kind = plan?.kind ?? StudyPlanKind.exam;
    _title = TextEditingController(text: plan?.title);
    _notes = TextEditingController(text: plan?.notes);
    _examDate = plan?.examDate;
    _weekdays = {...?plan?.studyWeekdays};
    if (plan == null) _weekdays.addAll([1, 3, 5]);
    _minutesPerDay = plan?.minutesPerDay ?? 60;
    _reminder = plan == null ? (19, 0) : plan.reminderTime;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickExamDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _examDate ?? today.add(const Duration(days: 14)),
      firstDate: _examDate != null && _examDate!.isBefore(today) ? _examDate! : today,
      lastDate: today.add(const Duration(days: 730)),
    );

    if (picked != null) setState(() => _examDate = picked);
  }

  Future<void> _pickReminder() async {
    final current = _reminder ?? (19, 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.$1, minute: current.$2),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );

    if (picked != null) setState(() => _reminder = (picked.hour, picked.minute));
  }

  String get _summary {
    final perWeek = _weekdays.length;
    final weekly = formatMinutes(perWeek * _minutesPerDay);
    final examDate = _examDate;

    if (_kind == StudyPlanKind.selfPaced || examDate == null) {
      return '$perWeek ${perWeek == 1 ? 'day' : 'days'} a week × ${formatMinutes(_minutesPerDay)} = $weekly a week.';
    }

    final today = DateUtils.dateOnly(DateTime.now());
    var studyDays = 0;

    for (var day = today; day.isBefore(examDate); day = day.add(const Duration(days: 1))) {
      if (_weekdays.contains(day.weekday)) studyDays++;
    }

    return '$studyDays study ${studyDays == 1 ? 'day' : 'days'} before ${formatPlanDate(examDate)}: about ${formatMinutes(studyDays * _minutesPerDay)} in total.';
  }

  Future<void> _submit() async {
    final title = _title.text.trim();

    if (title.isEmpty) return showError('Give the plan a title.');
    if (_kind == StudyPlanKind.exam && _examDate == null) return showError('Pick the exam date.');
    if (_weekdays.isEmpty) return showError('Choose at least one study day.');

    final navigator = Navigator.of(context);

    await runAction(() async {
      final input = PlanInput(
        kind: _kind,
        title: title,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        examDate: _kind == StudyPlanKind.exam ? _examDate : null,
        studyWeekdays: _weekdays.toList()..sort(),
        minutesPerDay: _minutesPerDay,
        timeZoneId: await ref.read(deviceTimeZoneProvider.future),
        reminderTime: _reminder,
      );

      final repository = ref.read(studyPlansRepositoryProvider);

      try {
        final plan = _editing ? await repository.updatePlan(widget.plan!.id, input) : await repository.createPlan(input);

        refreshStudyPlans(ref);

        if (!mounted) return;

        if (_editing) {
          context.pop();
        } else {
          context.pushReplacement('/study/${plan.id}', extra: plan);
        }
      } catch (e) {
        if (showServiceTierLimit(navigator, e)) return;

        rethrow;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final minuteOptions = {..._minuteOptions, _minutesPerDay}.toList()..sort();

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit plan' : 'New study plan')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: FilledButton(
            onPressed: busy ? null : _submit,
            child: busy ? const ButtonSpinner() : Text(_editing ? 'Save changes' : 'Create plan'),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (error != null) ...[ErrorBanner(message: error!), const SizedBox(height: 16)],
            const SectionLabel('What are you studying for?'),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (kind, title, hint) in [
                  (StudyPlanKind.exam, 'An exam', 'Count down to a date, catch up when behind'),
                  (StudyPlanKind.selfPaced, 'Self-paced', 'A weekly rhythm with no end date'),
                ]) ...[
                  if (kind == StudyPlanKind.selfPaced) const SizedBox(width: 10),
                  Expanded(
                    child: Semantics(
                      selected: _kind == kind,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: busy ? null : () => setState(() => _kind = kind),
                        child: Ink(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _kind == kind ? scheme.primaryContainer : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _kind == kind ? scheme.primary : scheme.outline, width: _kind == kind ? 2 : 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: theme.textTheme.titleMedium),
                              const SizedBox(height: 4),
                              Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _title,
              maxLength: 200,
              enabled: !busy,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Title',
                hintText: _kind == StudyPlanKind.exam ? 'Linear Algebra final' : 'Learn Python',
                counterText: '',
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notes,
              maxLength: 2000,
              enabled: !busy,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notes (optional)', counterText: ''),
            ),
            if (_kind == StudyPlanKind.exam) ...[
              const SizedBox(height: 14),
              PickTile(
                icon: Icons.event_outlined,
                label: 'Exam date',
                value: _examDate == null ? 'Pick a date' : formatPlanDate(_examDate!),
                onTap: busy ? null : _pickExamDate,
              ),
            ],
            const SizedBox(height: 24),
            const SectionLabel('Study days'),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var day = 1; day <= 7; day++) ...[
                  if (day > 1) const SizedBox(width: 6),
                  Expanded(
                    child: _DayToggle(
                      letter: _dayLetters[day - 1],
                      name: _dayNames[day - 1],
                      selected: _weekdays.contains(day),
                      onTap: busy
                          ? null
                          : () => setState(() => _weekdays.contains(day) ? _weekdays.remove(day) : _weekdays.add(day)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            const SectionLabel('Time per study day'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in minuteOptions)
                  ChoiceChip(
                    label: Text(formatMinutes(minutes)),
                    selected: _minutesPerDay == minutes,
                    onSelected: busy ? null : (_) => setState(() => _minutesPerDay = minutes),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            const SectionLabel('Reminder'),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Remind me on study days'),
              value: _reminder != null,
              onChanged: busy ? null : (on) => setState(() => _reminder = on ? (19, 0) : null),
            ),
            if (_reminder case (final hour, final minute))
              PickTile(
                icon: Icons.notifications_outlined,
                label: 'At',
                value: '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
                onTap: busy ? null : _pickReminder,
              ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
              child: Text(_summary, style: TextStyle(color: scheme.onPrimaryContainer)),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({required this.letter, required this.name, required this.selected, required this.onTap});

  final String letter;
  final String name;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: name,
      selected: selected,
      button: true,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          height: 44,
          decoration: BoxDecoration(
            color: selected ? scheme.onSurface : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? scheme.onSurface : scheme.outline),
          ),
          child: Center(
            child: Text(
              letter,
              style: TextStyle(fontWeight: FontWeight.w700, color: selected ? Colors.white : scheme.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}
