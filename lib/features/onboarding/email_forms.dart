import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_exception.dart';
import 'onboarding_providers.dart';

class AddEmailForm extends ConsumerStatefulWidget {
  const AddEmailForm({super.key});

  @override
  ConsumerState<AddEmailForm> createState() => _AddEmailFormState();
}

class _AddEmailFormState extends ConsumerState<AddEmailForm> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();

    if (email.isEmpty) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(onboardingRepositoryProvider).addUniversityEmail(email);
      ref.invalidate(universityEmailsProvider);
      _email.clear();
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: 'University email',
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy ? const _ButtonSpinner() : const Text('Send verification'),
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

class _VerifyTokenFormState extends ConsumerState<VerifyTokenForm> {
  final _token = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _token.text.trim();

    if (token.isEmpty) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(onboardingRepositoryProvider).verifyUniversityEmail(token);
      ref.invalidate(universityEmailsProvider);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _token,
          decoration: InputDecoration(
            labelText: 'Verification token',
            helperText: 'Paste the token from the email we sent you.',
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy ? const _ButtonSpinner() : const Text('Verify'),
        ),
      ],
    );
  }
}

class _ButtonSpinner extends StatelessWidget {
  const _ButtonSpinner();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2));
  }
}
