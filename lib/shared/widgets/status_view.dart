import 'package:flutter/material.dart';

import '../../core/network/api_exception.dart';

/// A centred message with an optional icon, title and action: for empty lists and failed loads.
class StatusView extends StatelessWidget {
  const StatusView({
    super.key,
    required this.message,
    this.icon,
    this.title,
    this.action,
    this.scrollable = false,
  });

  final String message;
  final IconData? icon;
  final String? title;
  final Widget? action;

  /// Lays the content out in an always-scrollable list, so a surrounding RefreshIndicator still works.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final children = [
      if (icon != null) ...[
        Icon(icon, size: 56, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
      ],
      if (title != null) ...[
        Text(title!, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
        const SizedBox(height: 6),
      ],
      Text(
        message,
        textAlign: TextAlign.center,
        style: title == null ? null : theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      if (action != null) ...[const SizedBox(height: 20), Center(child: action)],
    ];

    if (scrollable) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(32, 64, 32, 32),
        children: children,
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// A failed load with a "Try again" button.
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({super.key, required this.message, required this.onRetry, this.icon, this.title, this.scrollable = false});

  /// Shows [error] as an [ApiException] message, or [notFoundMessage] when the API answered 404.
  factory ErrorRetryView.fromError(
    Object error, {
    Key? key,
    required VoidCallback onRetry,
    String? notFoundMessage,
    bool scrollable = false,
  }) {
    final exception = ApiException.from(error);

    return ErrorRetryView(
      key: key,
      message: exception.statusCode == 404 && notFoundMessage != null ? notFoundMessage : exception.message,
      onRetry: onRetry,
      scrollable: scrollable,
    );
  }

  final String message;
  final VoidCallback onRetry;
  final IconData? icon;
  final String? title;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    return StatusView(
      icon: icon,
      title: title,
      message: message,
      scrollable: scrollable,
      action: FilledButton(onPressed: onRetry, child: const Text('Try again')),
    );
  }
}
