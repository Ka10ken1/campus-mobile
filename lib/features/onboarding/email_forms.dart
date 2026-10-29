import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/async_action.dart';
import '../../core/widgets/brand.dart';
import 'onboarding_providers.dart';

class AddEmailForm extends ConsumerStatefulWidget {
  const AddEmailForm({super.key});

  @override
  ConsumerState<AddEmailForm> createState() => _AddEmailFormState();
}

class _AddEmailFormState extends ConsumerState<AddEmailForm> with AsyncActionState<AddEmailForm> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();

    if (email.isEmpty) return;

    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).addUniversityEmail(email);
      ref.invalidate(universityEmailsProvider);
      _email.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.send,
          decoration: InputDecoration(
            labelText: 'University email',
            hintText: 'name@university.edu',
            prefixIcon: const Icon(Icons.alternate_email),
            errorText: error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : _submit,
          child: busy ? const ButtonSpinner() : const Text('Send verification'),
        ),
      ],
    );
  }
}

class VerifyTokenForm extends ConsumerStatefulWidget {
  const VerifyTokenForm({super.key});

  @override
  ConsumerState<VerifyTokenForm> createState() => _VerifyTokenFormState();
}

class _VerifyTokenFormState extends ConsumerState<VerifyTokenForm> with AsyncActionState<VerifyTokenForm> {
  final _token = TextEditingController();

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _token.text.trim();

    if (token.isEmpty) return;

    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).verifyUniversityEmail(token);
      ref.invalidate(universityEmailsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _token,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Verification token',
            helperText: 'Paste the token from the email we sent you.',
            prefixIcon: const Icon(Icons.key_rounded),
            errorText: error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : _submit,
          child: busy ? const ButtonSpinner() : const Text('Verify'),
        ),
      ],
    );
  }
}
