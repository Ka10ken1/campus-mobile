import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Firebase isn\'t configured, so push notifications are off: $e');
  }

  runApp(
    // Failed providers surface their error instead of retrying in the background.
    ProviderScope(retry: (_, _) => null, child: const CampusApp()),
  );
}
