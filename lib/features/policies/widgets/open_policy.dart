import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a policy page in the in-app browser, falling back to the system browser.
Future<void> openPolicy(BuildContext context, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);

  final opened = await _launch(url, LaunchMode.inAppBrowserView) || await _launch(url, LaunchMode.externalApplication);

  if (!opened) {
    messenger.showSnackBar(const SnackBar(content: Text('Couldn\'t open the page. Try again later.')));
  }
}

Future<bool> _launch(Uri url, LaunchMode mode) async {
  try {
    return await launchUrl(url, mode: mode);
  } catch (_) {
    return false;
  }
}
