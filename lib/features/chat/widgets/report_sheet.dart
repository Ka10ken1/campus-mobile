import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../shared/widgets/feedback.dart';

const _reasons = <(String, String)>[
  ('Spam', 'Spam'),
  ('Harassment', 'Harassment or bullying'),
  ('InappropriateContent', 'Inappropriate content'),
  ('Impersonation', 'Pretending to be someone else'),
  ('Other', 'Something else'),
];

/// Asks why the user is reporting, then sends the report with [submit].
/// Returns true if the report was sent.
Future<bool> showReportSheet(
  BuildContext context, {
  required String title,
  required Future<void> Function(String reason, String? details) submit,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ReportSheet(title: title, submit: submit),
  );

  if (sent == true && context.mounted) {
    showInfoSnack(context, 'Thanks, we\'ll review your report.');
  }

  return sent == true;
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.title, required this.submit});

  final String title;
  final Future<void> Function(String reason, String? details) submit;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _details = TextEditingController();
  String? _reason;
  var _sending = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;

    if (reason == null || _sending) return;

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      final details = _details.text.trim();

      await widget.submit(reason, details.isEmpty ? null : details);

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = ApiException.from(e).message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              RadioGroup<String>(
                groupValue: _reason,
                onChanged: (value) => setState(() => _reason = value),
                child: Column(
                  children: [
                    for (final (value, label) in _reasons)
                      RadioListTile<String>(
                        value: value,
                        title: Text(label),
                        contentPadding: EdgeInsets.zero,
                        enabled: !_sending,
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _details,
                enabled: !_sending,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details (optional)'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              FilledButton(
                onPressed: _reason == null || _sending ? null : _send,
                child: const Text('Send report'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
