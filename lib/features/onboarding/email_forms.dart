import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/async_action.dart';
import '../../core/widgets/brand.dart';
import 'models.dart';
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

class VerifyCodeForm extends ConsumerStatefulWidget {
  const VerifyCodeForm({super.key, required this.email});

  final UniversityEmail email;

  @override
  ConsumerState<VerifyCodeForm> createState() => _VerifyCodeFormState();
}

class _VerifyCodeFormState extends ConsumerState<VerifyCodeForm> with AsyncActionState<VerifyCodeForm> {
  static const _codeLength = 6;

  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim();

    if (code.length != _codeLength) {
      showError('Enter the $_codeLength-digit code.');
      return;
    }

    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).verifyUniversityEmail(id: widget.email.id, code: code);
      ref.invalidate(universityEmailsProvider);
    });
  }

  Future<void> _resend() async {
    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).addUniversityEmail(widget.email.email);
      _code.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('We sent you a new code.')));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(_codeLength),
          ],
          decoration: InputDecoration(
            labelText: 'Verification code',
            helperText: 'Enter the $_codeLength-digit code we sent to ${widget.email.email}.',
            helperMaxLines: 2,
            counterText: '',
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
        TextButton(
          onPressed: busy ? null : _resend,
          child: const Text('Resend code'),
        ),
      ],
    );
  }
}
