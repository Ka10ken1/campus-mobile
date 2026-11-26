import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/files/file_types.dart';
import '../data/models.dart';
import '../service_tier_providers.dart';

/// Explains a service tier limit the user just hit. Returns false, doing nothing, for any other error,
/// so callers can fall back to their usual error message. Takes the [navigator] captured before the request,
/// so it still works after an await or from a snackbar action.
bool showServiceTierLimit(NavigatorState navigator, Object error) {
  final exception = ApiException.from(error);

  if (!exception.isServiceTierLimit || !navigator.mounted) return false;

  final container = ProviderScope.containerOf(navigator.context, listen: false);
  final tierName = container.read(serviceTierProvider).value?.name;

  container.invalidate(serviceTierProvider);

  _showLimitDialog(navigator, exception, tierName);

  return true;
}

/// Explains, before anything is uploaded, that a picked file is over the user's upload limit.
void showUploadTooLarge(NavigatorState navigator, int limit) {
  if (!navigator.mounted) return;

  final tierName = ProviderScope.containerOf(navigator.context, listen: false).read(serviceTierProvider).value?.name;

  _showLimitDialog(
    navigator,
    ApiException(message: 'This file is too large.', feature: Features.uploadMaxSize, limit: limit),
    tierName,
  );
}

void _showLimitDialog(NavigatorState navigator, ApiException exception, String? tierName) {
  final context = navigator.context;

  final (title, body) = limitMessage(
    exception,
    tierName: tierName,
    now: DateTime.now(),
    localizations: MaterialLocalizations.of(context),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );

  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.hourglass_bottom_rounded),
      title: Text(title),
      content: Text(body),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('OK'))],
    ),
  );
}

/// The dialog's title and text for a limit error, worded per feature.
(String, String) limitMessage(
  ApiException error, {
  required String? tierName,
  required DateTime now,
  required MaterialLocalizations localizations,
  bool alwaysUse24HourFormat = false,
}) {
  final tier = tierName ?? 'your service tier';
  final limit = error.limit;

  if (limit == 0) return ('Not included in $tier', error.message);

  String when(DateTime? at) {
    if (at == null) return 'later';

    final local = at.toLocal();
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local), alwaysUse24HourFormat: alwaysUse24HourFormat);
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);

    return switch (day.difference(today).inDays) {
      <= 0 => 'at $time',
      1 => 'tomorrow at $time',
      _ => 'on ${localizations.formatMediumDate(local)}',
    };
  }

  return switch (error.feature) {
    Features.dailyConnectionRequests when limit != null => (
      'You\'ve sent $limit connection requests today',
      'That\'s the limit on $tier. You can send more ${when(error.resetsAt)}.',
    ),
    Features.uploadMaxSize when limit != null => (
      'This file is too large',
      'On $tier you can upload files up to ${formatFileSize(limit)}.',
    ),
    Features.crossUniversityDiscovery => (
      'Other universities are part of Pro',
      'On $tier you can find students at your university and nearby.',
    ),
    Features.activeStudyPlans when limit != null => (
      'You have $limit active study plan${limit == 1 ? '' : 's'}',
      'That\'s the limit on $tier. Archive or complete a plan to start or unlock another.',
    ),
    Features.monthlyAiHelperRequests when limit != null => (
      'You\'ve used your $limit AI requests this month',
      'That\'s the limit on $tier. They reset ${when(error.resetsAt)}.',
    ),
    _ => ('You\'ve reached a limit', error.message),
  };
}
