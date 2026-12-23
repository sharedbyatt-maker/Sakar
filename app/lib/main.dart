import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'state/translator_controller.dart';
import 'ui/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();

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
    final colorScheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0F766E),
      brightness: Brightness.dark,
    );

    return MaterialApp(
      title: 'Sakar',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: const Color(0xFF0B1116),
        cardTheme: CardThemeData(
          color: const Color(0xFF141E26),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      home: const HomeShell(),
    );
  }
}
