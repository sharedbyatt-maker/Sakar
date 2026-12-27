import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/sakar_theme.dart';
import 'state/translator_controller.dart';
import 'ui/home_shell.dart';

// Count errors locally. Never persist exception messages, input text or stack traces.
Future<void> _recordFailure(String kind) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('diagnostics_$kind', (prefs.getInt('diagnostics_$kind') ?? 0) + 1);
  } catch (_) {
    // Diagnostics must not trigger a second error.
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(_recordFailure('framework'));
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(_recordFailure('async'));
    return false;
  };
  final container = ProviderContainer();

  try {
    await container.read(translatorControllerProvider.notifier).ready;
  } catch (_) {
    // Fail closed if preferences are unreadable.
    container.read(translateApiProvider).offlineOnly = true;
    container.read(voiceServiceProvider).offlineOnly = true;
  }

  // Initialize AdMob in the background so startup never blocks on splash screen.
  unawaited(container.read(adServiceProvider).init());

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SakarApp(),
    ),
  );
}

class SakarApp extends StatelessWidget {
  const SakarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sakar',
      debugShowCheckedModeBanner: false,
      theme: SakarTheme.dark,
      home: const HomeShell(),
    );
  }
}
