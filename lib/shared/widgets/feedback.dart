import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';

/// Asks the user to confirm an action that can't easily be reversed.
/// Returns true only if they pressed the confirm button. With [requireText], the confirm
/// button stays disabled until the user types that exact text (for the most destructive actions).
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? requireText,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => _ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      requireText: requireText,
    ),
  );

  return confirmed == true;
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.requireText,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? requireText;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final required = widget.requireText;

    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (required != null) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _typed,
              autofocus: true,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: 'Type $required to confirm'),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(
          onPressed: required == null || _typed.text.trim() == required ? () => Navigator.pop(context, true) : null,
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// Shows [message] with an Undo button that runs [onUndo]. Replaces any snackbar already showing.
void showUndoSnack(BuildContext context, String message, VoidCallback onUndo) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(label: 'Undo', onPressed: onUndo),
      ),
    );
}

/// Shows [message] briefly. Replaces any snackbar already showing.
void showInfoSnack(BuildContext context, String message) => ScaffoldMessenger.of(context).showInfo(message);

/// Snackbars on a messenger captured before an `await`, when the context may no longer be mounted.
extension SnackBars on ScaffoldMessengerState {
  /// Shows [message] briefly. Replaces any snackbar already showing.
  void showInfo(String message) {
    this
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Shows why [error] happened, as the user-facing [ApiException] message.
  void showError(Object error) => showInfo(ApiException.from(error).message);
}
