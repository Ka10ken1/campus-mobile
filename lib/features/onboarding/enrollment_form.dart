import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../auth/session_controller.dart';
import 'models.dart';
import 'onboarding_providers.dart';

class EnrollmentForm extends ConsumerStatefulWidget {
  const EnrollmentForm({super.key, required this.verifiedEmails});

  final List<UniversityEmail> verifiedEmails;

  @override
  ConsumerState<EnrollmentForm> createState() => _EnrollmentFormState();
}

class _EnrollmentFormState extends ConsumerState<EnrollmentForm> {
  late UniversityEmail _email = widget.verifiedEmails.first;
  FieldOfStudy? _field;
  DegreeLevel _degree = DegreeLevel.bachelor;
  final _startYear = TextEditingController(text: DateTime.now().year.toString());
  final _graduationYear = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _startYear.dispose();
    _graduationYear.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final startYear = int.tryParse(_startYear.text.trim());
    final graduationText = _graduationYear.text.trim();
    final graduationYear = graduationText.isEmpty ? null : int.tryParse(graduationText);

    String? problem;

    if (_field == null) {
      problem = 'Choose your field of study.';
    } else if (startYear == null) {
      problem = 'Enter the year you started.';
    } else if (graduationText.isNotEmpty && graduationYear == null) {
      problem = 'Enter a valid graduation year.';
    } else if (graduationYear != null && graduationYear < startYear) {
      problem = 'Graduation can\'t be before the start year.';
    }

    if (problem != null) {
      setState(() => _error = problem);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(onboardingRepositoryProvider).createEnrollment(
            universityEmailId: _email.id,
            fieldOfStudyId: _field!.id,
            degreeLevel: _degree,
            startYear: startYear!,
            expectedGraduationYear: graduationYear,
          );
      // The router sends the user to their profile once they count as a student.
      await ref.read(sessionProvider.notifier).reload();
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fields = ref.watch(fieldsOfStudyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.verifiedEmails.length > 1) ...[
          DropdownButtonFormField<UniversityEmail>(
            initialValue: _email,
            decoration: const InputDecoration(labelText: 'University', border: OutlineInputBorder()),
            items: [
              for (final email in widget.verifiedEmails)
                DropdownMenuItem(value: email, child: Text(email.universityName)),
            ],
            onChanged: (value) => setState(() => _email = value ?? _email),
          ),
          const SizedBox(height: 16),
        ] else ...[
          Text(_email.universityName, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 16),
        ],
        fields.when(
          data: (items) => DropdownButtonFormField<FieldOfStudy>(
            initialValue: _field,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Field of study', border: OutlineInputBorder()),
            items: [for (final field in items) DropdownMenuItem(value: field, child: Text(field.name))],
            onChanged: (value) => setState(() => _field = value),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Column(
            children: [
              Text(ApiException.from(e).message),
              TextButton(onPressed: () => ref.invalidate(fieldsOfStudyProvider), child: const Text('Retry')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SegmentedButton<DegreeLevel>(
          segments: [for (final level in DegreeLevel.values) ButtonSegment(value: level, label: Text(level.label))],
          selected: {_degree},
          onSelectionChanged: (selection) => setState(() => _degree = selection.first),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _startYear,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Start year', border: OutlineInputBorder()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _graduationYear,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Graduation (optional)', border: OutlineInputBorder()),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Continue'),
        ),
      ],
    );
  }
}
