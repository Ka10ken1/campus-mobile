import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../shared/models/user.dart';

/// Picks one audience; it's saved as soon as the sheet closes on a choice.
Future<Audience?> showAudienceSheet(
  BuildContext context, {
  required String title,
  required String description,
  required Audience current,
  required Map<Audience, String> explanations,
}) {
  return showModalBottomSheet<Audience>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: RadioGroup<Audience>(
            groupValue: current,
            onChanged: (value) => Navigator.of(context).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontSize: 24)),
                const SizedBox(height: 6),
                Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 18),
                for (final audience in Audience.values) ...[
                  _AudienceOption(
                    audience: audience,
                    explanation: explanations[audience]!,
                    selected: audience == current,
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_rounded, size: 16, color: AppColors.onMintContainer),
                    const SizedBox(width: 6),
                    Text(
                      'Saved as soon as you choose',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _AudienceOption extends StatelessWidget {
  const _AudienceOption({required this.audience, required this.explanation, required this.selected});

  final Audience audience;
  final String explanation;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Material(
      color: selected ? const Color(0xFFF4F2FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: selected ? AppColors.iris : scheme.outline, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pop(audience),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Radio<Audience>(value: audience),
              const SizedBox(width: 4),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(audience.label, style: theme.textTheme.titleMedium),
                      Text(
                        explanation,
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
