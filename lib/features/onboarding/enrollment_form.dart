import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import '../../core/async_action.dart';
import '../../core/theme.dart';
import '../../core/widgets/brand.dart';
import '../../core/widgets/error_banner.dart';
import '../auth/session_controller.dart';
import 'models.dart';
import 'onboarding_providers.dart';

final _yearFormatters = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)];

class EnrollmentForm extends ConsumerStatefulWidget {
  const EnrollmentForm({super.key, required this.verifiedEmails});

  final List<UniversityEmail> verifiedEmails;

  @override
  ConsumerState<EnrollmentForm> createState() => _EnrollmentFormState();
}

class _EnrollmentFormState extends ConsumerState<EnrollmentForm> with AsyncActionState<EnrollmentForm> {
  late UniversityEmail _email = widget.verifiedEmails.first;
  FieldOfStudy? _field;
  DegreeLevel _degree = DegreeLevel.bachelor;
  final _startYear = TextEditingController(text: DateTime.now().year.toString());
  final _graduationYear = TextEditingController();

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

    if (problem != null) return showError(problem);

    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).createEnrollment(
            universityEmailId: _email.id,
            fieldOfStudyId: _field!.id,
            degreeLevel: _degree,
            startYear: startYear!,
            expectedGraduationYear: graduationYear,
          );
      // The router sends the user to their profile once they have an active enrollment.
      await ref.read(sessionProvider.notifier).reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fields = ref.watch(fieldsOfStudyProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.verifiedEmails.length > 1)
          DropdownButtonFormField<UniversityEmail>(
            initialValue: _email,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'University', prefixIcon: Icon(Icons.school_outlined)),
            items: [
              for (final email in widget.verifiedEmails)
                DropdownMenuItem(value: email, child: Text(email.universityName)),
            ],
            onChanged: (value) => setState(() => _email = value ?? _email),
          )
        else
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: IconBadge(
                icon: Icons.school_outlined,
                background: scheme.primaryContainer,
                foreground: scheme.onPrimaryContainer,
              ),
              title: Text(_email.universityName),
              subtitle: Text(_email.email),
              trailing: const Icon(Icons.verified, color: AppColors.mint),
            ),
          ),
        const SizedBox(height: 16),
        fields.when(
          data: (items) => DropdownButtonFormField<FieldOfStudy>(
            initialValue: _field,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Field of study', prefixIcon: Icon(Icons.menu_book_outlined)),
            items: [for (final field in items) DropdownMenuItem(value: field, child: Text(field.name))],
            onChanged: (value) => setState(() => _field = value),
          ),
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Column(
            children: [
              Text(ApiException.from(e).message),
              TextButton(onPressed: () => ref.invalidate(fieldsOfStudyProvider), child: const Text('Retry')),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Degree', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<DegreeLevel>(
          showSelectedIcon: false,
          segments: [for (final level in DegreeLevel.values) ButtonSegment(value: level, label: Text(level.label))],
          selected: {_degree},
          onSelectionChanged: (selection) => setState(() => _degree = selection.first),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _startYear,
                keyboardType: TextInputType.number,
                inputFormatters: _yearFormatters,
                decoration: const InputDecoration(labelText: 'Start year'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _graduationYear,
                keyboardType: TextInputType.number,
                inputFormatters: _yearFormatters,
                decoration: const InputDecoration(labelText: 'Graduation (optional)'),
              ),
            ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: 16),
          ErrorBanner(message: error!),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: busy ? null : _submit,
          child: busy ? const ButtonSpinner() : const Text('Continue'),
        ),
      ],
    );
  }
}
