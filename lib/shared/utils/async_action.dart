import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../core/network/api_exception.dart';

/// Busy/error bookkeeping for a screen or form that runs one API action at a time.
mixin AsyncActionState<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  /// Runs [action] and shows its failure as [error]. Ignored while another action is running.
  Future<void> runAction(Future<void> Function() action) async {
    if (busy) return;

    setState(() {
      busy = true;
      error = null;
    });

    try {
      await action();
    } catch (e, stackTrace) {
      // Response bodies and URLs can contain personal data; keep them out of release logs.
      if (kDebugMode) {
        debugPrint('Action failed: $e');

        if (e is DioException) {
          debugPrint('${e.requestOptions.method} ${e.requestOptions.uri} -> ${e.response?.statusCode} ${e.response?.data}');
        }

        debugPrint('$stackTrace');
      }

      if (mounted) setState(() => error = ApiException.from(e).message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void showError(String message) => setState(() => error = message);
}
