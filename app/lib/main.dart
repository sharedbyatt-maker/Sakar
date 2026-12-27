import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/sakar_theme.dart';
import 'state/translator_controller.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
