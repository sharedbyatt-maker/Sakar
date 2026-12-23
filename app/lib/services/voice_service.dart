import 'dart:io';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../core/languages.dart';

/// Unified Android + iOS Voice Service ($0 OS SpeechRecognizer + OS TextToSpeech).
///
/// Key safeguards:
/// - Mic/TTS collision guard: stops TTS before starting Mic and waits for TTS
///   completion in Ping-Pong Live Mode so speaker output never echoes into the mic.
/// - iOS audio routing fix: configures AVAudioSession with `defaultToSpeaker`.
/// - Checks whether the device has a Burmese (`my-MM`) TTS voice installed.
class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool _ttsReady = false;
  bool _burmeseTtsAvailable = false;

  bool get isListening => _stt.isListening;
  bool get burmeseTtsAvailable => _burmeseTtsAvailable;

  Future<bool> ensureReady() async {
    if (!_ttsReady) {
      if (Platform.isIOS) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playAndRecord,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
          ],
          IosTextToSpeechAudioMode.voicePrompt,
        );
      }
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      try {
        final avail = await _tts.isLanguageAvailable('my-MM');
        _burmeseTtsAvailable = avail == true || avail == 1;
      } catch (_) {
        _burmeseTtsAvailable = false;
      }
      _ttsReady = true;
    }

    if (!_sttReady) {
      try {
        _sttReady = await _stt.initialize(
          debugLogging: false,
        );
      } catch (_) {
        _sttReady = false;
      }
    }
    return _sttReady;
  }

  Future<bool> startListening({
    required AppLanguage language,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
    Duration pauseFor = const Duration(seconds: 2),
  }) async {
    try {
      final ready = await ensureReady();
      if (!ready) return false;

      // Prevent speaker audio from echoing into the microphone.
      await _tts.stop();
      if (onStatus != null) {
        _stt.statusListener = onStatus;
      }

      await _stt.listen(
        localeId: language.asrLocale,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        listenFor: const Duration(seconds: 30),
        pauseFor: pauseFor,
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopListening() async {
    if (_stt.isListening) {
      await _stt.stop();
    }
  }

  Future<void> speak({
    required String text,
    required AppLanguage language,
    double speed = 1.0,
    bool allowBurmeseIfAvailable = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await ensureReady();

    if (!language.supportsNativeTts) {
      if (!allowBurmeseIfAvailable || !_burmeseTtsAvailable) return;
    }

    if (_stt.isListening) {
      await _stt.stop();
    }
    // flutter_tts uses 0.5 as normal speed on iOS/Android (~0.38 for 0.75x).
    final mappedRate = (0.5 * speed).clamp(0.25, 0.75);
    await _tts.stop();
    await _tts.setLanguage(language.ttsLocale);
    await _tts.setSpeechRate(mappedRate);
    await _tts
        .speak(trimmed)
        .timeout(const Duration(seconds: 12), onTimeout: () => null);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }
}
