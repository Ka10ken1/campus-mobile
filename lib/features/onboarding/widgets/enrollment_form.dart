import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme.dart';
import '../../../shared/models/enrollment.dart';
import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../../../shared/widgets/error_banner.dart';
import '../../../shared/widgets/picker_field.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../auth/session_controller.dart';
import '../data/models.dart';
import '../onboarding_providers.dart';

final _yearFormatters = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)];

const _earliestYear = 1990;
const _longestDegreeYears = 10;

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
  final _startYear = TextEditingController();
  final _graduationYear = TextEditingController();

  String? _fieldError;
  String? _startYearError;
  String? _graduationError;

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

    // Check everything at once so each problem shows next to its own field.
    final thisYear = DateTime.now().year;
    String? fieldError;
    String? startYearError;
    String? graduationError;

    if (_field == null) fieldError = 'Choose your field of study.';

    if (startYear == null) {
      startYearError = 'Enter the year you started.';
    } else if (startYear < _earliestYear || startYear > thisYear + 1) {
      startYearError = 'Enter a year between $_earliestYear and ${thisYear + 1}.';
    }

    if (graduationText.isNotEmpty) {
      if (graduationYear == null) {
        graduationError = 'Enter a valid year.';
      } else if (startYear != null && graduationYear < startYear) {
        graduationError = 'Can\'t be before the start year.';
      } else if (startYear != null && graduationYear > startYear + _longestDegreeYears) {
        graduationError = 'That\'s too far after the start year.';
      }
    }

    if (fieldError != null || startYearError != null || graduationError != null) {
      setState(() {
        _fieldError = fieldError;
        _startYearError = startYearError;
        _graduationError = graduationError;
      });

      return;
    }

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
          PickerField<UniversityEmail>(
            label: 'University',
            icon: Icons.school_outlined,
            value: _email,
            valueLabel: _email.universityName,
            options: [
              for (final email in widget.verifiedEmails)
                PickerOption(value: email, label: email.universityName, subtitle: email.email),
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
          data: (items) => PickerField<FieldOfStudy>(
            label: 'Field of study',
            icon: Icons.menu_book_outlined,
            value: _field,
            valueLabel: _field?.name,
            options: [for (final field in items) PickerOption(value: field, label: field.name)],
            onChanged: (value) => setState(() {
              _field = value;
              _fieldError = null;
            }),
          ),
          loading: () => const Skeleton(child: SkeletonBox(height: 56, radius: 12)),
          error: (e, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ErrorBanner(message: ApiException.from(e).message),
              TextButton(onPressed: () => ref.invalidate(fieldsOfStudyProvider), child: const Text('Retry')),
            ],
          ),
        ),
        if (_fieldError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Semantics(
              liveRegion: true,
              child: Text(_fieldError!, style: theme.textTheme.bodySmall?.copyWith(color: scheme.error)),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _startYear,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: _yearFormatters,
                onChanged: (_) {
                  if (_startYearError != null) setState(() => _startYearError = null);
                },
                decoration: InputDecoration(
                  labelText: 'Start year',
                  hintText: 'e.g. ${DateTime.now().year}',
                  errorText: _startYearError,
                  errorMaxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _graduationYear,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: _yearFormatters,
                onChanged: (_) {
                  if (_graduationError != null) setState(() => _graduationError = null);
                },
                onSubmitted: (_) => busy ? null : _submit(),
                decoration: InputDecoration(
                  labelText: 'Graduation (optional)',
                  errorText: _graduationError,
                  errorMaxLines: 2,
                ),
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
