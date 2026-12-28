import 'dart:io';
import 'dart:async';
import 'package:flutter/services.dart';
import '../core/live_turn.dart';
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
  static const _local = MethodChannel('sakar/device_voice');
  bool _localListening = false;
  bool _localSpeaking = false;
  DateTime? _localUntil;
  bool get _preferLocal => Platform.isAndroid &&
      (_localUntil?.isAfter(DateTime.now()) ?? false);
  int _speechEpoch = 0;
  int _listenEpoch = 0;
  bool _sttJustCancelled = false;
  bool offlineOnly = false;
  bool preferOfflineBurmeseMic = true;

  VoiceService([this._offlineAi]);

  bool get isListening => _localListening || _stt.isListening || _offlineAsrListening;
  bool get isOfflineBurmeseListening => _offlineAsrListening;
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

  Future<void> _prepareTts() async {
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

  }

  Future<bool> ensureReady() async {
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

  Future<void> _setAndroidBeepMuted(bool muted, {bool immediate = false}) async {
    if (!Platform.isAndroid) return;
    try {
      await _local.invokeMethod<void>('muteBeep', {
        'muted': muted,
        'immediate': immediate,
      });
    } on PlatformException {
      // Ignore if engine is tearing down.
    } on MissingPluginException {
      // Ignore in VM/unit tests.
    }
  }

  Future<bool> startListening({
    required AppLanguage language,
    required void Function(String text, bool isFinal) onResult,
    void Function(String status)? onStatus,
    void Function(String)? onFailure,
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
            pauseFor: pauseFor,
            onSpeech: () {
              if (epoch == _listenEpoch) onStatus?.call('speech');
            },
            onResult: (words, isFinal) {
              if (epoch != _listenEpoch) return;
              if (isFinal) _offlineAsrListening = false;
              onResult(words, isFinal);
            },
            onError: (message) {
              if (epoch != _listenEpoch) return;
              _offlineAsrListening = false;
              onFailure?.call(message.contains('ခွင့်') ? 'permission' : 'recognition');
            },
          );
          if (epoch != _listenEpoch) return false;
          if (started) {
            unawaited(_setAndroidBeepMuted(false, immediate: true));
            return true;
          }
          _offlineAsrListening = false;
        }
      }

      if (offlineOnly || _preferLocal) {
        if (!Platform.isAndroid) return false;
        _localListening = true;
        _local.setMethodCallHandler((call) async {
          if (!_localListening || epoch != _listenEpoch || call.arguments['id'] != epoch) return;
          final value = call.arguments['value'] as String;
          if (call.method == 'error') {
            _localListening = false;
            _localUntil = null;
            unawaited(_setAndroidBeepMuted(false));
            onFailure?.call(!offlineOnly && value.startsWith('language_') ? 'recognition' : value);
          } else if (call.method == 'speech') {
            onStatus?.call('speech');
          } else {
            final done = call.method == 'final';
            if (done) {
              _localListening = false;
              unawaited(_setAndroidBeepMuted(false));
            }
            onResult(value, done);
          }
        });
        try {
          await _setAndroidBeepMuted(true);
          final ok = await _local.invokeMethod<bool>('listen',
              {'locale': language.ttsLocale, 'id': epoch, 'pauseMs': pauseFor.inMilliseconds});
          if (epoch != _listenEpoch) return false;
          if (ok == true) return true;
        } on PlatformException catch (e) {
          if (epoch != _listenEpoch) return false;
          if (e.code == 'permission' || (offlineOnly && e.code.startsWith('unsupported'))) {
            _localListening = false;
            unawaited(_setAndroidBeepMuted(false));
            onFailure?.call(e.code);
            return false;
          }
        }
        _localListening = false;
        _localUntil = null;
        unawaited(_setAndroidBeepMuted(false));
        if (offlineOnly) return false;
      }
      final ready = await ensureReady();
      if (!ready || offlineOnly || epoch != _listenEpoch) return false;

      if (Platform.isAndroid && _sttJustCancelled) {
        _sttJustCancelled = false;
        await Future.delayed(const Duration(milliseconds: 120));
        if (epoch != _listenEpoch) return false;
      }

      _stt.statusListener = (status) {
        if (epoch == _listenEpoch) onStatus?.call(status);
      };
      _stt.errorListener = (error) {
        if (epoch != _listenEpoch) return;
        unawaited(_setAndroidBeepMuted(false));
        if (error.errorMsg.contains('network')) {
          _localUntil = DateTime.now().add(const Duration(seconds: 30));
        }
        onFailure?.call(error.errorMsg);
      };
      await _setAndroidBeepMuted(true);
      await _stt.listen(
        listenOptions: SpeechListenOptions(
          localeId: language.asrLocale,
          listenFor: const Duration(seconds: 90),
          pauseFor: pauseFor,
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
        onResult: (result) {
          if (epoch == _listenEpoch) {
            if (result.finalResult) {
              unawaited(_setAndroidBeepMuted(false));
            }
            onResult(result.recognizedWords, result.finalResult);
          }
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Stops recording for offline Burmese ASR while letting it finish decoding
  /// and emit `asrFinal` (used when the user taps Stop on manual Burmese mic).
  Future<bool> finishBurmeseListening() async {
    if (!_offlineAsrListening) return false;
    await _offlineAi?.stopBurmeseAsr();
    return true;
  }

  Future<void> stopListening() async {
    _listenEpoch++;
    if (_localListening || _stt.isListening) {
      unawaited(_setAndroidBeepMuted(false));
    }
    if (_localListening) {
      _localListening = false;
      try {
        await _local.invokeMethod<void>('cancel');
      } on PlatformException {
        // Activity teardown may have already destroyed this recognizer.
      }
    }
    if (_offlineAsrListening) {
      _offlineAsrListening = false;
      await _offlineAi?.cancelBurmeseAsr();
    }
    if (_stt.isListening) {
      _sttJustCancelled = true;
      try {
        await _stt.cancel();
      } on PlatformException {
        _sttReady = false;
      }
    }
  }

  Future<void> speak({
    required String text,
    required AppLanguage language,
    double speed = 1.0,
    bool allowBurmeseIfAvailable = false,
    bool preferDevice = false,
  }) async {
    final epoch = ++_speechEpoch;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _setAndroidBeepMuted(false, immediate: true);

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
        if (_ttsReady) await _tts.stop();
        if (epoch != _speechEpoch) return;
        var played = 0;
        for (final part in LiveTurn.speechChunks(trimmed)) {
          if (epoch != _speechEpoch) return;
          if (!await ai.speakBurmese(part, speed: speed)) {
            if (epoch != _speechEpoch) return;
            await ai.stopBurmeseSpeech();
            if (offlineOnly || played > 0) throw StateError('voice unavailable');
            break;
          }
          played++;
        }
        if (played > 0) return;
      }
    }

    if (epoch != _speechEpoch) return;
    if (offlineOnly || (Platform.isAndroid && (preferDevice || _preferLocal))) {
      if (!Platform.isAndroid) throw StateError('offline voice unavailable');
      _localSpeaking = true;
      try {
        for (final part in LiveTurn.speechChunks(trimmed)) {
          if (epoch != _speechEpoch) return;
          final seconds = (8 + part.runes.length / (4 * speed)).ceil().clamp(12, 120);
          final ok = await _local.invokeMethod<bool>('speak', {
            'locale': language.ttsLocale, 'text': part, 'speed': speed,
          }).timeout(Duration(seconds: seconds.toInt()));
          if (ok != true) throw StateError('local voice unavailable');
        }
      } on TimeoutException {
        if (epoch == _speechEpoch) await _local.invokeMethod<void>('stop');
        rethrow;
      } finally {
        if (epoch == _speechEpoch) _localSpeaking = false;
      }
      return;
    }
    await _prepareTts();
    if (epoch != _speechEpoch || offlineOnly) return;

    if (!language.supportsNativeTts) {
      if (!allowBurmeseIfAvailable || !_burmeseTtsAvailable) throw StateError('voice unavailable');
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
    for (final part in LiveTurn.speechChunks(trimmed)) {
      if (epoch != _speechEpoch || offlineOnly) return;
      final seconds = (8 + part.runes.length / (4 * speed)).ceil().clamp(12, 120);
      try {
        final ok = await _tts.speak(part).timeout(Duration(seconds: seconds.toInt()));
        if (epoch == _speechEpoch && ok == 0) throw StateError('speech interrupted');
      } on TimeoutException {
        if (epoch == _speechEpoch) await _tts.stop();
        rethrow;
      }
    }
  }

  Future<void> stopSpeaking() async {
    _speechEpoch++;
    if (_localSpeaking) {
      _localSpeaking = false;
      await _local.invokeMethod<void>('stop');
    }
    await _offlineAi?.stopBurmeseSpeech();
    if (_ttsReady) {
      try {
        await _tts.stop();
      } on PlatformException {
        _ttsReady = false;
      }
    }
  }
}
