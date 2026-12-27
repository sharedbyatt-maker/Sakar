import 'dart:io';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../core/languages.dart';
import 'offline_ai_service.dart';

/// Unified Android + iOS Voice Service:
/// - Offline Burmese TTS via Nara Mini v1 (when a voice pack is installed)
/// - Offline Burmese STT via Freococo ASR + Silero VAD (when bundled & preferred)
/// - OS SpeechRecognizer + OS TextToSpeech for EN/TH/JP/CN & fallbacks
class VoiceService {
  final OfflineAiService? _offlineAi;
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool _ttsReady = false;
  bool _burmeseTtsAvailable = false;
  bool _hasOfflineBurmeseVoice = false;
  bool _hasOfflineBurmeseAsr = false;
  bool _offlineAsrListening = false;
  int _speechEpoch = 0;
  int _listenEpoch = 0;
  bool offlineOnly = false;
  bool preferOfflineBurmeseMic = true;

  VoiceService([this._offlineAi]);

  bool get isListening => _stt.isListening || _offlineAsrListening;
  bool get burmeseTtsAvailable =>
      _burmeseTtsAvailable || _hasOfflineBurmeseVoice;
  bool get offlineBurmeseVoiceReady => _hasOfflineBurmeseVoice;
  bool get offlineBurmeseAsrReady => _hasOfflineBurmeseAsr;

  Future<OfflineAiStatus> refreshOfflineCapabilities() async {
    final ai = _offlineAi;
    if (ai == null) return const OfflineAiStatus();
    final status = await ai.getStatus();
    _hasOfflineBurmeseVoice = status.hasInstalledVoice;
    _hasOfflineBurmeseAsr = status.asrAvailable;
    return status;
  }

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

    await refreshOfflineCapabilities();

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
    void Function()? onFailure,
    Duration pauseFor = const Duration(seconds: 2),
  }) async {
    try {
      final epoch = ++_listenEpoch;
      // Prevent speaker audio (OS TTS or Nara) from echoing into the mic.
      await stopSpeaking();
      if (epoch != _listenEpoch) return false;

      // Use offline Freococo Burmese ASR when bundled & preferred (works without Google Services!).
      final ai = _offlineAi;
      if (language.apiCode == 'my' && ai != null && (preferOfflineBurmeseMic || offlineOnly)) {
        if (!_hasOfflineBurmeseAsr) {
          await refreshOfflineCapabilities();
        }
        if (epoch != _listenEpoch) return false;
        if (_hasOfflineBurmeseAsr) {
          _offlineAsrListening = true;
          final started = await ai.startBurmeseAsr(
            onResult: (words, isFinal) {
              if (isFinal) _offlineAsrListening = false;
              onResult(words, isFinal);
            },
            onError: (_) {
              onFailure?.call();
              _offlineAsrListening = false;
            },
          );
          if (started) return true;
          _offlineAsrListening = false;
        }
      }

      if (offlineOnly) return false;
      final ready = await ensureReady();
      if (!ready || offlineOnly || epoch != _listenEpoch) return false;

      if (onStatus != null) {
        _stt.statusListener = onStatus;
      }

      _stt.errorListener = (_) => onFailure?.call();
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
    _listenEpoch++;
    if (_offlineAsrListening) {
      _offlineAsrListening = false;
      await _offlineAi?.stopBurmeseAsr();
    }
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
    final epoch = ++_speechEpoch;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    // Prefer Nara Mini v1 offline Burmese voice when installed!
    final ai = _offlineAi;
    if (language.apiCode == 'my' && ai != null) {
      if (!_hasOfflineBurmeseVoice) {
        await refreshOfflineCapabilities();
      }
      if (_hasOfflineBurmeseVoice) {
        if (_offlineAsrListening) {
          _offlineAsrListening = false;
          await ai.cancelBurmeseAsr();
        }
        if (_stt.isListening) await _stt.stop();
        await _tts.stop();
        if (epoch != _speechEpoch) return;
        await ai.speakBurmese(trimmed, speed: speed);
        return;
      }
    }

    if (offlineOnly) return;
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
    if (epoch != _speechEpoch || offlineOnly) return;
    await _tts
        .speak(trimmed)
        .timeout(const Duration(seconds: 12), onTimeout: () => null);
  }

  Future<void> stopSpeaking() async {
    _speechEpoch++;
    await _offlineAi?.stopBurmeseSpeech();
    await _tts.stop();
  }
}
