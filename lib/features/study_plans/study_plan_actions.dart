import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/widgets/feedback.dart';
import '../service_tier/widgets/limit_dialog.dart';
import 'study_plans_providers.dart';

/// Runs a study plan change from a screen, not a form: a tier limit opens the limit dialog,
/// any other failure shows as a snackbar. Plans are reloaded either way. Returns whether it succeeded.
Future<bool> runStudyAction(BuildContext context, WidgetRef ref, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);

  try {
    await action();

    return true;
  } catch (e) {
    if (!showServiceTierLimit(navigator, e)) {
      messenger.showError(e);
    }

    return false;
  } finally {
    refreshStudyPlans(ref);
  }
}
