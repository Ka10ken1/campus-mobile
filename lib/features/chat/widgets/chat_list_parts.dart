import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../../../shared/widgets/skeleton.dart';

class JumpToLatestButton extends StatelessWidget {
  const JumpToLatestButton({super.key, required this.unseen, required this.onPressed});

  final int unseen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = FloatingActionButton.small(
      heroTag: null,
      tooltip: unseen == 0 ? 'Jump to latest' : '$unseen new messages. Jump to latest',
      onPressed: onPressed,
      backgroundColor: Colors.white,
      foregroundColor: AppColors.iris,
      child: const Icon(Icons.keyboard_arrow_down_rounded),
    );

    if (unseen == 0) return button;

    return Badge(label: Text('$unseen'), backgroundColor: AppColors.coral, child: button);
  }
}

class ChatNotice extends StatelessWidget {
  const ChatNotice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

/// Bubbles on both sides, anchored to the bottom like the real list.
class MessagesSkeleton extends StatelessWidget {
  const MessagesSkeleton({super.key});

  static const _bubbles = [(false, 0.55, 40.0), (true, 0.4, 40.0), (true, 0.62, 58.0), (false, 0.35, 40.0), (false, 0.6, 58.0), (true, 0.45, 40.0)];

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        reverse: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        children: [
          for (final (mine, widthFactor, height) in _bubbles)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: widthFactor,
                  child: SkeletonBox(height: height, radius: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A strip above the messages when refreshing them failed but older ones are still showing.
class RefreshFailedBanner extends StatelessWidget {
  const RefreshFailedBanner({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.errorContainer,
      child: InkWell(
        onTap: onRetry,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.refresh, size: 18, color: scheme.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Couldn\'t refresh. Tap to retry.', style: TextStyle(color: scheme.onErrorContainer)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
