import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../state/translator_controller.dart';

/// Fullscreen large-text card to show to a taxi driver, shopkeeper, or doctor.
class FullscreenCardScreen extends ConsumerWidget {
  final String text;
  final AppLanguage language;

  const FullscreenCardScreen({
    super.key,
    required this.text,
    required this.language,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    '${language.flag} ${language.nativeName}',
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 40,
                        height: 1.45,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              if (language.supportsNativeTts)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: () => ctrl.speakPhrase(text, language),
                      icon: const Icon(Icons.volume_up),
                      label: const Text('အသံဖွင့်ပြရန်'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
