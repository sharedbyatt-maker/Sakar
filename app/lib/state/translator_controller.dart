import 'dart:async';
import '../core/live_turn.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_config.dart';
import '../core/languages.dart';
import '../data/local_db.dart';
import '../data/phrasebook_repo.dart';
import '../data/translate_api.dart';
import '../services/ad_service.dart';
import '../services/offline_ai_service.dart';
import '../services/voice_service.dart';

enum ActiveMic { none, foreign, myanmar }

enum TranslateContext {
  daily('daily', 'နေ့စဉ်'),
  medical('medical', 'ဆေးရုံ'),
  work('work', 'အလုပ်ခွင်'),
  worker('worker', 'စက်ရုံ');

  final String apiValue;
  final String label;
  const TranslateContext(this.apiValue, this.label);
}

class ConversationTurn {
  final bool canShare;
  final bool isFromMyanmar;
  final String sourceText;
  final String translatedText;
  final String? pronunciation;
  final AppLanguage foreignLang;
  final DateTime timestamp;

  const ConversationTurn({
    this.canShare = false,
    required this.isFromMyanmar,
    required this.sourceText,
    required this.translatedText,
    this.pronunciation,
    required this.foreignLang,
    required this.timestamp,
  });
}

class TranslatorState {
  final AppLanguage foreignLang;
  final String foreignText;
  final String? foreignPronunciation;
  final String myanmarText;
  final ActiveMic activeMic;
  final bool liveModeActive;
  final bool simulMode;
  final bool liveSoundMuted;
  final bool isTranslating;
  final bool flipTopPanel;
  final bool autoSpeakForeign;
  final bool spokenBurmese;
  final String toneMode; // 'polite' | 'casual'
  final String speakerGender; // 'male' | 'female'
  final TranslateContext contextMode;
  final List<ConversationTurn> liveTranscript;
  final double ttsSpeed;
  final double burmeseFontSize;
  final String? errorMessage;
  final String engine;
  final bool lastWasCached;
  final bool lastWasOfflineAi;
  final bool preferOfflineBurmeseMic;
  final bool offlineModeOnly;
  final bool privateMode;
  final bool offlineBurmeseVoiceReady;
  final bool offlineBurmeseAsrReady;
  final bool offlineTranslatorReady;
  final bool adFreeActive;

  const TranslatorState({
    this.foreignLang = AppLanguages.thai,
    this.foreignText = '',
    this.foreignPronunciation,
    this.myanmarText = '',
    this.activeMic = ActiveMic.none,
    this.liveModeActive = false,
    this.simulMode = false,
    this.liveSoundMuted = false,
    this.isTranslating = false,
    this.flipTopPanel = false,
    this.autoSpeakForeign = true,
    this.spokenBurmese = true,
    this.toneMode = 'polite',
    this.speakerGender = 'male',
    this.contextMode = TranslateContext.daily,
    this.liveTranscript = const [],
    this.ttsSpeed = 1.0,
    this.burmeseFontSize = 18.0,
    this.errorMessage,
    this.engine = '',
    this.lastWasCached = false,
    this.lastWasOfflineAi = false,
    this.preferOfflineBurmeseMic = true,
    this.offlineModeOnly = false,
    this.privateMode = false,
    this.offlineBurmeseVoiceReady = false,
    this.offlineBurmeseAsrReady = false,
    this.offlineTranslatorReady = false,
    this.adFreeActive = false,
  });

  TranslatorState copyWith({
    AppLanguage? foreignLang,
    String? foreignText,
    String? foreignPronunciation,
    bool clearPronunciation = false,
    String? myanmarText,
    ActiveMic? activeMic,
    bool? liveModeActive,
    bool? simulMode,
    bool? liveSoundMuted,
    bool? isTranslating,
    bool? flipTopPanel,
    bool? autoSpeakForeign,
    bool? spokenBurmese,
    String? toneMode,
    String? speakerGender,
    TranslateContext? contextMode,
    List<ConversationTurn>? liveTranscript,
    double? ttsSpeed,
    double? burmeseFontSize,
    String? errorMessage,
    bool clearError = false,
    String? engine,
    bool? lastWasCached,
    bool? lastWasOfflineAi,
    bool? preferOfflineBurmeseMic,
    bool? offlineModeOnly,
    bool? privateMode,
    bool? offlineBurmeseVoiceReady,
    bool? offlineBurmeseAsrReady,
    bool? offlineTranslatorReady,
    bool? adFreeActive,
  }) {
    return TranslatorState(
      foreignLang: foreignLang ?? this.foreignLang,
      foreignText: foreignText ?? this.foreignText,
      foreignPronunciation: clearPronunciation
          ? null
          : (foreignPronunciation ?? this.foreignPronunciation),
      myanmarText: myanmarText ?? this.myanmarText,
      activeMic: activeMic ?? this.activeMic,
      liveModeActive: liveModeActive ?? this.liveModeActive,
      simulMode: simulMode ?? this.simulMode,
      liveSoundMuted: liveSoundMuted ?? this.liveSoundMuted,
      isTranslating: isTranslating ?? this.isTranslating,
      flipTopPanel: flipTopPanel ?? this.flipTopPanel,
      autoSpeakForeign: autoSpeakForeign ?? this.autoSpeakForeign,
      spokenBurmese: spokenBurmese ?? this.spokenBurmese,
      toneMode: toneMode ?? this.toneMode,
      speakerGender: speakerGender ?? this.speakerGender,
      contextMode: contextMode ?? this.contextMode,
      liveTranscript: liveTranscript ?? this.liveTranscript,
      ttsSpeed: ttsSpeed ?? this.ttsSpeed,
      burmeseFontSize: burmeseFontSize ?? this.burmeseFontSize,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      engine: engine ?? this.engine,
      lastWasCached: lastWasCached ?? this.lastWasCached,
      lastWasOfflineAi: lastWasOfflineAi ?? this.lastWasOfflineAi,
      preferOfflineBurmeseMic:
          preferOfflineBurmeseMic ?? this.preferOfflineBurmeseMic,
      offlineModeOnly: offlineModeOnly ?? this.offlineModeOnly,
      privateMode: privateMode ?? this.privateMode,
      offlineBurmeseVoiceReady:
          offlineBurmeseVoiceReady ?? this.offlineBurmeseVoiceReady,
      offlineBurmeseAsrReady:
          offlineBurmeseAsrReady ?? this.offlineBurmeseAsrReady,
      offlineTranslatorReady:
          offlineTranslatorReady ?? this.offlineTranslatorReady,
      adFreeActive: adFreeActive ?? this.adFreeActive,
    );
  }
}

final localDbProvider = Provider<LocalDb>((ref) => LocalDb());
final translateApiProvider = Provider<TranslateApi>(
  (ref) => TranslateApi(
    ref.read(localDbProvider),
    null,
    ref.read(offlineAiServiceProvider),
  ),
);
final phrasebookRepoProvider =
    Provider<PhrasebookRepo>((ref) => PhrasebookRepo());
final voiceServiceProvider = Provider<VoiceService>(
  (ref) => VoiceService(ref.read(offlineAiServiceProvider)),
);
final adServiceProvider = Provider<AdService>((ref) => AdService());

final translatorControllerProvider =
    StateNotifierProvider<TranslatorController, TranslatorState>((ref) {
  return TranslatorController(
    api: ref.read(translateApiProvider),
    db: ref.read(localDbProvider),
    voice: ref.read(voiceServiceProvider),
    ads: ref.read(adServiceProvider),
  );
});

class TranslatorController extends StateNotifier<TranslatorState> {
  final TranslateApi api;
  final LocalDb db;
  final VoiceService voice;
  final AdService ads;
  Timer? _adFreeTimer;
  Timer? _micTimer;
  TurnPhase phase = TurnPhase.idle;
  int _translationFailures = 0;
  String _pendingSpeech = '';
  ActiveMic _pendingTarget = ActiveMic.none;
  Future<void> _silence() async {
    await Future.wait([voice.stopListening(), voice.stopSpeaking()]);
  }
  int _session = 0;
  bool _current(int id) => mounted && id == _session;
  late final Future<void> ready;

  Future<void> setPrivate(bool enabled) async {
    api.privateMode = enabled;
    voice.offlineOnly = enabled || state.offlineModeOnly;
    api.clearMemoryCache();
    clearTexts();
    clearTranscript();
    await stopLiveMode();
    state = state.copyWith(privateMode: enabled);
  }

  TranslatorController({
    required this.api,
    required this.db,
    required this.voice,
    required this.ads,
  }) : super(const TranslatorState()) {
    ready = _loadPrefs();
  }

  @override
  void dispose() {
    _adFreeTimer?.cancel();
    _session++;
    _micTimer?.cancel();
    unawaited(_silence());
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    api.dictionary.addAll({
      for (final key in prefs.getKeys().where((k) => k.startsWith('term:')))
        key: prefs.getString(key) ?? '',
    });
    final langCode = prefs.getString('foreign_lang') ?? 'th';
    final autoSpeak = prefs.getBool('auto_speak') ?? true;
    final spokenMy = prefs.getBool('spoken_burmese') ?? true;
    final tone = prefs.getString('tone_mode') ?? 'polite';
    final gender = prefs.getString('speaker_gender') ?? 'male';
    final speed = prefs.getDouble('tts_speed') ?? 1.0;
    final fontSize = prefs.getDouble('my_font_size') ?? 18.0;
    final preferOfflineMyMic =
        prefs.getBool('prefer_offline_my_mic') ?? true;
    final offlineOnly = prefs.getBool('offline_mode_only') ?? false;
    final simulMode = prefs.getBool('simul_mode') ?? false;
    final liveSoundMuted = prefs.getBool('live_sound_muted') ?? false;
    final remainingAdFree = await ads.remainingAdFree();
    api.offlineOnly = offlineOnly;
    voice.offlineOnly = offlineOnly;
    voice.preferOfflineBurmeseMic = preferOfflineMyMic;
    state = state.copyWith(
      foreignLang: AppLanguages.byApiCode(langCode),
      autoSpeakForeign: autoSpeak,
      spokenBurmese: spokenMy,
      toneMode: tone,
      speakerGender: gender,
      ttsSpeed: speed,
      burmeseFontSize: fontSize,
      preferOfflineBurmeseMic: preferOfflineMyMic,
      offlineModeOnly: offlineOnly,
      simulMode: simulMode,
      liveSoundMuted: liveSoundMuted,
      adFreeActive: remainingAdFree > Duration.zero,
    );
    if (remainingAdFree > Duration.zero) {
      _adFreeTimer?.cancel();
      _adFreeTimer = Timer(remainingAdFree, () {
        if (mounted) {
          state = state.copyWith(adFreeActive: false);
        }
      });
    }
    unawaited(refreshOfflineStatus());
  }

  Future<OfflineAiStatus> refreshOfflineStatus() async {
    final status = await voice.refreshOfflineCapabilities();
    if (!mounted) return status;
    state = state.copyWith(
      offlineBurmeseVoiceReady: status.hasInstalledVoice,
      offlineBurmeseAsrReady: status.asrAvailable,
      offlineTranslatorReady: status.translatorReady,
    );
    return status;
  }

  Future<void> setPreferOfflineBurmeseMic(bool value) async {
    voice.preferOfflineBurmeseMic = value;
    state = state.copyWith(preferOfflineBurmeseMic: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('prefer_offline_my_mic', value);
  }

  Future<void> setOfflineModeOnly(bool value) async {
    api.offlineOnly = value;
    voice.offlineOnly = value || api.privateMode;
    clearTranscript();
    clearTexts();
    await stopLiveMode();
    state = state.copyWith(offlineModeOnly: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('offline_mode_only', value);
  }

  Future<void> setForeignLanguage(AppLanguage lang) async {
    await stopLiveMode();
    clearTranscript();
    clearTexts();
    state = state.copyWith(
      foreignLang: lang,
      clearError: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('foreign_lang', lang.apiCode);
  }

  void setContextMode(TranslateContext mode) {
    unawaited(stopLiveMode());
    clearTranscript();
    state = state.copyWith(contextMode: mode);
  }

  Future<void> toggleToneMode() async {
    final next = state.toneMode == 'polite' ? 'casual' : 'polite';
    state = state.copyWith(toneMode: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tone_mode', next);
  }

  Future<void> toggleSpeakerGender() async {
    final next = state.speakerGender == 'male' ? 'female' : 'male';
    state = state.copyWith(speakerGender: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('speaker_gender', next);
  }

  void clearTranscript() {
    state = state.copyWith(liveTranscript: const []);
  }

  void clearTexts() {
    _pendingSpeech = '';
    _pendingTarget = ActiveMic.none;
    state = state.copyWith(
      foreignText: '',
      myanmarText: '',
      clearPronunciation: true,
      engine: '',
      lastWasOfflineAi: false,
      lastWasCached: false,
      clearError: true,
    );
  }

  void toggleFlipTop() {
    state = state.copyWith(flipTopPanel: !state.flipTopPanel);
  }

  Future<void> setAutoSpeak(bool value) async {
    state = state.copyWith(autoSpeakForeign: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_speak', value);
  }

  Future<void> setSpokenBurmese(bool value) async {
    state = state.copyWith(spokenBurmese: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('spoken_burmese', value);
  }

  Future<void> setTtsSpeed(double speed) async {
    state = state.copyWith(ttsSpeed: speed);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('tts_speed', speed);
  }

  Future<void> adjustBurmeseFontSize(double delta) async {
    final next = (state.burmeseFontSize + delta).clamp(14.0, 28.0);
    state = state.copyWith(burmeseFontSize: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('my_font_size', next);
  }

  Future<void> setSimulMode(bool enabled) async {
    state = state.copyWith(simulMode: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('simul_mode', enabled);
    if (state.liveModeActive) {
      await _startListeningTurn(enabled ? ActiveMic.foreign : ActiveMic.myanmar);
    }
  }

  Future<void> toggleLiveSoundMuted() async {
    final next = !state.liveSoundMuted;
    state = state.copyWith(liveSoundMuted: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('live_sound_muted', next);
    if (next) {
      await voice.stopSpeaking();
    }
  }

  /// Ping-Pong Hands-Free Live Interpreter Mode (MY <-> Foreign automatically,
  /// or Foreign -> MY continuous listen-only when [simulMode] is enabled).
  Future<void> toggleLiveMode() async {
    if (state.liveModeActive) {
      final pending =
          state.activeMic != ActiveMic.none ? _pendingSpeech.trim() : '';
      final fromMy = _pendingTarget == ActiveMic.myanmar;
      await stopLiveMode();
      if (pending.isNotEmpty) {
        unawaited(translateText(text: pending, fromMyanmar: fromMy));
      }
      return;
    }
    clearTranscript();
    state = state.copyWith(liveModeActive: true, clearError: true);
    await _startListeningTurn(
      state.simulMode ? ActiveMic.foreign : ActiveMic.myanmar,
    );
  }

  Future<void> stopLiveMode() async {
    _session++;
    phase = TurnPhase.idle;
    _translationFailures = 0;
    _pendingSpeech = '';
    _pendingTarget = ActiveMic.none;
    _micTimer?.cancel();
    state = state.copyWith(liveModeActive: false, activeMic: ActiveMic.none,
      isTranslating: false);
    await _silence();
  }

  Future<void> toggleMic(ActiveMic target) async {
    if (state.liveModeActive) {
      await stopLiveMode();
    }
    if (state.activeMic == target) {
      if (target == ActiveMic.myanmar && voice.isOfflineBurmeseListening) {
        // Let FreococoAsr stop recording, finish decoding the full buffer, and emit asrFinal.
        await voice.finishBurmeseListening();
        return;
      }
      final pending = _pendingTarget == target ? _pendingSpeech.trim() : '';
      _session++;
      phase = TurnPhase.idle;
      _translationFailures = 0;
      _pendingSpeech = '';
      _pendingTarget = ActiveMic.none;
      _micTimer?.cancel();
      state = state.copyWith(activeMic: ActiveMic.none, isTranslating: false);
      await _silence();
      if (pending.isNotEmpty) {
        unawaited(
          translateText(
            text: pending,
            fromMyanmar: target == ActiveMic.myanmar,
          ),
        );
      }
      return;
    }
    await _startListeningTurn(target);
  }

  Future<void> _startListeningTurn(ActiveMic target, {
    int failures = 0, String prefix = '', int segments = 0, bool keepError = false,
  }) async {
    final id = ++_session;
    _micTimer?.cancel();
    await voice.stopListening();
    if (!_current(id)) return;
    final my = target == ActiveMic.myanmar;
    final lang = my ? AppLanguages.myanmar : state.foreignLang;
    var currentPrefix = prefix;
    phase = currentPrefix.isEmpty ? TurnPhase.listening : TurnPhase.continuing;
    _pendingTarget = target;
    _pendingSpeech = currentPrefix;
    state = state.copyWith(activeMic: target, clearError: !keepError, isTranslating: false);
    var ended = false;
    final pause = LiveTurn.pauseFor(lang.apiCode, continuing: currentPrefix.isNotEmpty);
    var partial = '';
    var hearing = false;
    var awaitingFinal = false;
    final elapsed = Stopwatch()..start();

    void commit(String words) {
      _pendingSpeech = '';
      _pendingTarget = ActiveMic.none;
      unawaited(translateText(text: words, fromMyanmar: my));
    }

    void finish(String words, {String? error}) {
      if (!_current(id) || ended) return;
      ended = true;
      _micTimer?.cancel();
      state = state.copyWith(activeMic: ActiveMic.none);
      final live = state.liveModeActive;
      final permanent = error != null && (error.contains('permission') ||
          error.contains('language_unavailable') || error.contains('language_not_supported') ||
          error.contains('unsupported'));
      final silence = error == null || error.contains('no_match') ||
          error.contains('speech_timeout');
      // Salvage partial text on silence or transient recognizer hiccups
      // (e.g. Android error_client / error_busy / recognition).
      final piece = words.trim().isNotEmpty ? words.trim() : (!permanent ? partial : '');
      final combined = LiveTurn.join(currentPrefix, piece, lang.apiCode);
      final maxSegments = my ? 5 : (live ? 10 : 12);
      if (piece.isNotEmpty) {
        final boundary = words.trim().isEmpty || elapsed.elapsed.inSeconds >= 27 ||
            (elapsed.elapsedMilliseconds < 1200 && partial.isNotEmpty);
        final shouldContinueForeignManual = !my && !live;
        final shouldContinueForeignLive = !my && live && !LiveTurn.terminal(combined);
        final shouldContinueBurmeseLive = my && live && !LiveTurn.terminal(combined) &&
            (boundary || LiveTurn.incomplete(combined, lang.apiCode));
        if (segments < maxSegments &&
            (shouldContinueForeignManual ||
                shouldContinueForeignLive ||
                shouldContinueBurmeseLive)) {
          _pendingTarget = target;
          _pendingSpeech = combined;
          state = my ? state.copyWith(myanmarText: combined) : state.copyWith(foreignText: combined);
          unawaited(_startListeningTurn(target, prefix: combined, segments: segments + 1));
        } else {
          commit(combined);
        }
        return;
      }
      if (currentPrefix.isNotEmpty && (silence || !permanent)) {
        commit(currentPrefix);
        return;
      }
      if (live && !permanent && failures < (silence ? 5 : 3)) {
        phase = TurnPhase.recovering;
        _micTimer = Timer(Duration(milliseconds: 300 * (failures + 1)), () {
          if (_current(id) && state.liveModeActive) {
            unawaited(_startListeningTurn(target, failures: failures + 1,
              prefix: currentPrefix, segments: segments, keepError: keepError));
          }
        });
        return;
      }
      unawaited(stopLiveMode());
      phase = TurnPhase.paused;
      state = state.copyWith(errorMessage: LiveTurn.micError(error, lang.burmeseName, voice.offlineOnly));
    }

    void watchdog(Duration delay) {
      _micTimer?.cancel();
      _micTimer = Timer(delay, () => finish('', error: 'speech_timeout'));
    }

    watchdog(const Duration(seconds: 100));
    final started = await voice.startListening(
      language: lang,
      pauseFor: pause,
      onFailure: (cause) => finish('', error: cause),
      onStatus: (status) {
        if (!_current(id) || ended) return;
        if (status == 'speech') {
          awaitingFinal = false;
          hearing = true;
          watchdog(const Duration(seconds: 100));
        } else if (status == 'done' || status == 'notListening') {
          awaitingFinal = true;
          watchdog(const Duration(milliseconds: 1300));
        }
      },
      onResult: (words, isFinal) {
        if (!_current(id) || ended) return;
        if (isFinal) {
          finish(words);
          return;
        }
        final incoming = words.trim();
        if (incoming.isEmpty) return;
        hearing = true;
        if (partial.isNotEmpty &&
            LiveTurn.isPartialReset(partial, incoming, lang.apiCode)) {
          currentPrefix = LiveTurn.join(currentPrefix, partial, lang.apiCode);
        }
        partial = incoming;
        watchdog(awaitingFinal ? const Duration(milliseconds: 1300) : const Duration(seconds: 100));
        final preview = LiveTurn.join(currentPrefix, partial, lang.apiCode);
        _pendingTarget = target;
        _pendingSpeech = preview;
        state = my ? state.copyWith(myanmarText: preview)
                   : state.copyWith(foreignText: preview);
      },
    );
    if (!_current(id) || ended) return;
    if (!started) {
      finish('', error: voice.offlineOnly ? 'unsupported' : 'start_failed');
    } else if (currentPrefix.isNotEmpty && !hearing && !awaitingFinal) {
      final grace = (!my && !LiveTurn.incomplete(currentPrefix, lang.apiCode))
          ? LiveTurn.continuationGrace(lang.apiCode, live: state.liveModeActive)
          : pause;
      watchdog(grace);
    }
  }

  Future<void> translateText({
    required String text,
    required bool fromMyanmar,
    bool autoDetect = false,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final id = ++_session;
    _micTimer?.cancel();
    phase = TurnPhase.translating;
    if (state.activeMic != ActiveMic.none || voice.isListening) {
      await voice.stopListening();
      if (!_current(id)) return;
    }
    final srcCode = autoDetect
        ? 'auto'
        : (fromMyanmar ? AppLanguages.myanmar.apiCode : state.foreignLang.apiCode);
    final dst = fromMyanmar ? state.foreignLang : AppLanguages.myanmar;

    state = state.copyWith(
      engine: '',
      lastWasCached: false,
      lastWasOfflineAi: false,
      isTranslating: true,
      clearError: true,
      myanmarText: fromMyanmar ? trimmed : state.myanmarText,
      foreignText: fromMyanmar ? state.foreignText : trimmed,
    );

    try {
      final recent = state.liveTranscript
          .skip(state.liveTranscript.length > 3 ? state.liveTranscript.length - 3 : 0)
          .where((t) => t.canShare)
          .map((t) => {'source': t.sourceText, 'translated': t.translatedText})
          .toList();

      final result = await api.translate(
        text: trimmed,
        from: srcCode,
        to: dst.apiCode,
        context: state.contextMode.apiValue,
        tone: state.toneMode,
        speakerGender: state.speakerGender,
        includePronunciation: fromMyanmar,
        spokenBurmese: state.spokenBurmese,
        forceOffline: state.offlineModeOnly,
        live: state.liveModeActive,
        recentTurns: state.liveModeActive && !voice.offlineOnly ? recent : const [],
      );

      if (!_current(id)) return;
      _translationFailures = 0;
      final turn = ConversationTurn(
        canShare: state.liveModeActive && !result.fromOfflineAi &&
            result.engine != 'Dictionary' && !voice.offlineOnly,
        isFromMyanmar: fromMyanmar,
        sourceText: trimmed,
        translatedText: result.text,
        pronunciation: result.pronunciation,
        foreignLang: state.foreignLang,
        timestamp: DateTime.now(),
      );

      final updatedTranscript = [
        ...state.liveTranscript,
        turn,
      ];
      if (updatedTranscript.length > 40) {
        updatedTranscript.removeAt(0);
      }

      state = state.copyWith(
        isTranslating: false,
        foreignText: fromMyanmar ? result.text : trimmed,
        foreignPronunciation: fromMyanmar ? result.pronunciation : null,
        clearPronunciation: !fromMyanmar,
        myanmarText: fromMyanmar ? trimmed : result.text,
        engine: result.engine ?? '',
        lastWasCached: result.fromCache,
        lastWasOfflineAi: result.fromOfflineAi,
        liveTranscript: updatedTranscript,
      );

      if (!api.privateMode && state.contextMode != TranslateContext.medical) {
        unawaited(db.addHistory(
          HistoryItem(
            sourceLang: result.detectedLang ?? (fromMyanmar ? 'my' : state.foreignLang.apiCode),
            targetLang: dst.apiCode,
            sourceText: trimmed,
            translatedText: result.text,
            createdAt: DateTime.now().millisecondsSinceEpoch,
          ),
        ).catchError((Object _) {
          if (_current(id)) {
            state = state.copyWith(errorMessage: 'မှတ်တမ်း မသိမ်းနိုင်ပါ။');
          }
        }));
      }

      if (!_current(id)) return;
      // Speak output and wait for completion before Ping-Pong switches mic.
      if (result.text.isNotEmpty &&
          ((state.liveModeActive && !state.liveSoundMuted) ||
              (!state.liveModeActive &&
                  state.autoSpeakForeign &&
                  (fromMyanmar || state.offlineBurmeseVoiceReady)))) {
        phase = TurnPhase.speaking;
        try {
          await voice.speak(text: result.text, language: dst, speed: state.ttsSpeed,
            preferDevice: result.fromOfflineAi, allowBurmeseIfAvailable: !fromMyanmar);
        } catch (_) {
          if (!_current(id)) return;
          await voice.stopSpeaking();
          if (!_current(id)) return;
          state = state.copyWith(errorMessage: 'အသံမဖတ်နိုင်ပါ။ ဘာသာပြန်စာကို ကြည့်ပါ။');
        }
      }
      if (!_current(id)) return;
      if (state.liveModeActive) {
        phase = TurnPhase.switching;
        final nextSpeaker = state.simulMode
            ? ActiveMic.foreign
            : (fromMyanmar ? ActiveMic.foreign : ActiveMic.myanmar);
        await Future.delayed(
          state.liveSoundMuted
              ? const Duration(milliseconds: 120)
              : const Duration(milliseconds: 350),
        );
        if (_current(id) && state.liveModeActive) {
          await _startListeningTurn(nextSpeaker);
        }
      } else {
        phase = TurnPhase.idle;
        ads.recordCompletedTurn(isBusy: state.activeMic != ActiveMic.none);
      }
    } catch (e) {
      if (!_current(id)) return;
      if (state.liveModeActive && ++_translationFailures <= 2) {
        phase = TurnPhase.recovering;
        state = state.copyWith(isTranslating: false, errorMessage: e.toString());
        _micTimer = Timer(const Duration(milliseconds: 2500), () {
          if (_current(id) && state.liveModeActive) {
            unawaited(
              _startListeningTurn(
                fromMyanmar ? ActiveMic.myanmar : ActiveMic.foreign,
                keepError: true,
              ),
            );
          }
        });
        return;
      }
      phase = TurnPhase.paused;
      state = state.copyWith(
        isTranslating: false,
        liveModeActive: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> _playManual({required String text, required AppLanguage language,
      required double speed, bool allowBurmeseIfAvailable = false}) async {
    if (state.liveModeActive || voice.isListening) await stopLiveMode();
    final id = _session;
    try {
      await voice.speak(text: text, language: language, speed: speed,
          allowBurmeseIfAvailable: allowBurmeseIfAvailable);
    } catch (_) {
      if (_current(id)) state = state.copyWith(errorMessage: 'အသံမဖတ်နိုင်ပါ။ ဘာသာစကားအသံကို စစ်ပါ။');
    }
  }

  Future<void> speakForeign({double? overrideSpeed}) async {
    if (state.foreignText.trim().isEmpty) return;
    await _playManual(
      text: state.foreignText,
      language: state.foreignLang,
      speed: overrideSpeed ?? state.ttsSpeed,
    );
  }

  Future<void> speakMyanmar({double? overrideSpeed}) async {
    if (state.myanmarText.trim().isEmpty) return;
    await _playManual(
      text: state.myanmarText,
      language: AppLanguages.myanmar,
      speed: overrideSpeed ?? state.ttsSpeed,
      allowBurmeseIfAvailable: true,
    );
  }

  Future<void> speakPhrase(
    String text,
    AppLanguage lang, {
    double? overrideSpeed,
  }) async {
    await _playManual(
      text: text,
      language: lang,
      speed: overrideSpeed ?? state.ttsSpeed,
    );
  }

  Future<bool> activateRewardedAdFree() async {
    return ads.showRewardedAdFree(
      onGranted: () {
        state = state.copyWith(adFreeActive: true);
        _adFreeTimer?.cancel();
        _adFreeTimer = Timer(AppConfig.rewardedAdFreeDuration, () {
          if (mounted) {
            state = state.copyWith(adFreeActive: false);
          }
        });
      },
    );
  }
}
