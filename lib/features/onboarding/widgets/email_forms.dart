import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/utils/async_action.dart';
import '../../../shared/widgets/brand.dart';
import '../data/models.dart';
import '../onboarding_providers.dart';

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

class AddEmailForm extends ConsumerStatefulWidget {
  const AddEmailForm({super.key});

  @override
  ConsumerState<AddEmailForm> createState() => _AddEmailFormState();
}

class _AddEmailFormState extends ConsumerState<AddEmailForm> with AsyncActionState<AddEmailForm> {
  final _email = TextEditingController();
  String? _formatError;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();

    if (email.isEmpty) {
      setState(() => _formatError = 'Enter your university email.');
      return;
    }

    if (!_emailPattern.hasMatch(email)) {
      setState(() => _formatError = 'That doesn\'t look like an email address.');
      return;
    }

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
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'University email',
            hintText: 'name@university.edu',
            prefixIcon: const Icon(Icons.alternate_email),
            errorText: _formatError ?? error,
            errorMaxLines: 2,
          ),
          onChanged: (_) {
            if (_formatError != null) setState(() => _formatError = null);
          },
          onSubmitted: (_) => busy ? null : _submit(),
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
  static const _resendCooldown = 30;

  final _code = TextEditingController();
  Timer? _cooldownTimer;
  var _cooldown = 0;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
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

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = _resendCooldown);

    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();

      setState(() => _cooldown--);

      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;

    await runAction(() async {
      await ref.read(onboardingRepositoryProvider).addUniversityEmail(widget.email.email);
      _code.clear();

      if (mounted) {
        _startCooldown();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('We sent a new code to ${widget.email.email}.')));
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
          // Verify as soon as the last digit is in, so there's no button to hunt for.
          onChanged: (value) {
            if (value.length == _codeLength && !busy) _submit();
          },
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
          onPressed: busy || _cooldown > 0 ? null : _resend,
          child: Text(_cooldown > 0 ? 'Resend code in ${_cooldown}s' : 'Resend code'),
        ),
      ],
    );
  }
}
