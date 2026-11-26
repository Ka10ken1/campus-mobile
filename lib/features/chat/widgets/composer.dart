import 'package:flutter/material.dart';

import '../../../core/theme.dart';

OutlineInputBorder _pillBorder(Color color, {double width = 1}) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide(color: color, width: width));

class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.hint,
    this.editing = false,
    this.banner,
    this.attachment,
    this.onAttach,
    this.hasAttachment = false,
  });

  final String hint;

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;

  /// Saving an edit instead of sending a new message.
  final bool editing;

  /// Shown above the input while replying or editing.
  final Widget? banner;

  /// The picked file, shown above the input.
  final Widget? attachment;

  /// Opens the file picker; null while editing.
  final VoidCallback? onAttach;

  /// A file is picked, so the message can be sent without text.
  final bool hasAttachment;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?banner,
          ?attachment,
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (onAttach != null)
                IconButton(
                  tooltip: 'Attach a photo or PDF',
                  icon: const Icon(Icons.attach_file_rounded),
                  onPressed: onAttach,
                ),
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  minLines: 1,
                  maxLines: 5,
                  maxLength: 2000,
                  // Only show the counter once the user is close to the limit.
                  buildCounter: (context, {required currentLength, required isFocused, required maxLength}) =>
                      currentLength < 1800 || maxLength == null
                          ? null
                          : Text('$currentLength/$maxLength', style: Theme.of(context).textTheme.labelSmall),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: hint,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    border: _pillBorder(Theme.of(context).colorScheme.outline),
                    enabledBorder: _pillBorder(Theme.of(context).colorScheme.outline),
                    focusedBorder: _pillBorder(Theme.of(context).colorScheme.primary, width: 2),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) {
                  final canSend = value.text.trim().isNotEmpty || (hasAttachment && !editing);

                  return IconButton.filled(
                    tooltip: editing ? 'Save' : 'Send',
                    onPressed: canSend ? onSend : null,
                    icon: Icon(editing ? Icons.check_rounded : Icons.send_rounded),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Replying to Nino: ..." or "Editing message" above the input, with a button to cancel.
class ComposerBanner extends StatelessWidget {
  const ComposerBanner({super.key, required this.icon, required this.title, required this.text, required this.onClose});

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 6, right: 4),
      padding: const EdgeInsets.fromLTRB(12, 6, 0, 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
        border: const Border(left: BorderSide(color: AppColors.iris, width: 3)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.irisDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.irisDeep)),
                Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
          IconButton(tooltip: 'Cancel', icon: const Icon(Icons.close_rounded), onPressed: onClose),
        ],
      ),
    );
  }
}
