import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/languages.dart';
import '../data/local_db.dart';
import '../data/phrasebook_repo.dart';
import '../data/translate_api.dart';
import '../services/ad_service.dart';
import '../services/voice_service.dart';

enum ActiveMic { none, foreign, myanmar }

class TranslatorState {
  final AppLanguage foreignLang;
  final String foreignText;
  final String myanmarText;
  final ActiveMic activeMic;
  final bool isTranslating;
  final bool flipTopPanel;
  final bool autoSpeakForeign;
  final bool spokenBurmese;
  final double ttsSpeed;
  final double burmeseFontSize;
  final String? errorMessage;
  final bool lastWasCached;
  final bool adFreeActive;

  const TranslatorState({
    this.foreignLang = AppLanguages.thai,
    this.foreignText = '',
    this.myanmarText = '',
    this.activeMic = ActiveMic.none,
    this.isTranslating = false,
    this.flipTopPanel = false,
    this.autoSpeakForeign = true,
    this.spokenBurmese = true,
    this.ttsSpeed = 1.0,
    this.burmeseFontSize = 26.0,
    this.errorMessage,
    this.lastWasCached = false,
    this.adFreeActive = false,
  });

  TranslatorState copyWith({
    AppLanguage? foreignLang,
    String? foreignText,
    String? myanmarText,
    ActiveMic? activeMic,
    bool? isTranslating,
    bool? flipTopPanel,
    bool? autoSpeakForeign,
    bool? spokenBurmese,
    double? ttsSpeed,
    double? burmeseFontSize,
    String? errorMessage,
    bool clearError = false,
    bool? lastWasCached,
    bool? adFreeActive,
  }) {
    return TranslatorState(
      foreignLang: foreignLang ?? this.foreignLang,
      foreignText: foreignText ?? this.foreignText,
      myanmarText: myanmarText ?? this.myanmarText,
      activeMic: activeMic ?? this.activeMic,
      isTranslating: isTranslating ?? this.isTranslating,
      flipTopPanel: flipTopPanel ?? this.flipTopPanel,
      autoSpeakForeign: autoSpeakForeign ?? this.autoSpeakForeign,
      spokenBurmese: spokenBurmese ?? this.spokenBurmese,
      ttsSpeed: ttsSpeed ?? this.ttsSpeed,
      burmeseFontSize: burmeseFontSize ?? this.burmeseFontSize,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastWasCached: lastWasCached ?? this.lastWasCached,
      adFreeActive: adFreeActive ?? this.adFreeActive,
    );
  }
}

final localDbProvider = Provider<LocalDb>((ref) => LocalDb());
final translateApiProvider =
    Provider<TranslateApi>((ref) => TranslateApi(ref.read(localDbProvider)));
final phrasebookRepoProvider =
    Provider<PhrasebookRepo>((ref) => PhrasebookRepo());
final voiceServiceProvider = Provider<VoiceService>((ref) => VoiceService());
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

  TranslatorController({
    required this.api,
    required this.db,
    required this.voice,
    required this.ads,
  }) : super(const TranslatorState()) {
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final langCode = prefs.getString('foreign_lang') ?? 'th';
    final autoSpeak = prefs.getBool('auto_speak') ?? true;
    final spokenMy = prefs.getBool('spoken_burmese') ?? true;
    final speed = prefs.getDouble('tts_speed') ?? 1.0;
    final fontSize = prefs.getDouble('my_font_size') ?? 26.0;
    state = state.copyWith(
      foreignLang: AppLanguages.byApiCode(langCode),
      autoSpeakForeign: autoSpeak,
      spokenBurmese: spokenMy,
      ttsSpeed: speed,
      burmeseFontSize: fontSize,
    );
  }

  Future<void> setForeignLanguage(AppLanguage lang) async {
    await voice.stopListening();
    await voice.stopSpeaking();
    state = state.copyWith(
      foreignLang: lang,
      activeMic: ActiveMic.none,
      clearError: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('foreign_lang', lang.apiCode);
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
    final next = (state.burmeseFontSize + delta).clamp(18.0, 38.0);
    state = state.copyWith(burmeseFontSize: next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('my_font_size', next);
  }

  Future<void> toggleMic(ActiveMic target) async {
    if (state.activeMic == target) {
      await voice.stopListening();
      state = state.copyWith(activeMic: ActiveMic.none);
      return;
    }

    await voice.stopListening();
    final listenLang =
        target == ActiveMic.myanmar ? AppLanguages.myanmar : state.foreignLang;

    state = state.copyWith(activeMic: target, clearError: true);
    final started = await voice.startListening(
      language: listenLang,
      onResult: (words, isFinal) {
        if (target == ActiveMic.myanmar) {
          state = state.copyWith(myanmarText: words);
        } else {
          state = state.copyWith(foreignText: words);
        }
        if (isFinal) {
          state = state.copyWith(activeMic: ActiveMic.none);
          if (words.trim().isNotEmpty) {
            translateText(
              text: words,
              fromMyanmar: target == ActiveMic.myanmar,
            );
          }
        }
      },
    );

    if (!started) {
      state = state.copyWith(
        activeMic: ActiveMic.none,
        errorMessage:
            'အသံဖမ်းစနစ် (Google Speech Services) မရပါ — ခွင့်ပြုချက်နှင့် Speech engine ကို စစ်ပါ။',
      );
    }
  }

  Future<void> translateText({
    required String text,
    required bool fromMyanmar,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final src = fromMyanmar ? AppLanguages.myanmar : state.foreignLang;
    final dst = fromMyanmar ? state.foreignLang : AppLanguages.myanmar;

    state = state.copyWith(
      isTranslating: true,
      clearError: true,
      myanmarText: fromMyanmar ? trimmed : state.myanmarText,
      foreignText: fromMyanmar ? state.foreignText : trimmed,
    );

    try {
      final result = await api.translate(
        text: trimmed,
        from: src.apiCode,
        to: dst.apiCode,
      );

      state = state.copyWith(
        isTranslating: false,
        foreignText: fromMyanmar ? result.text : trimmed,
        myanmarText: fromMyanmar ? trimmed : result.text,
        lastWasCached: result.fromCache,
      );

      await db.addHistory(
        HistoryItem(
          sourceLang: src.apiCode,
          targetLang: dst.apiCode,
          sourceText: trimmed,
          translatedText: result.text,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );

      // Option A: Speak automatically only when target is Foreign (EN/TH/JP/CN).
      if (fromMyanmar && state.autoSpeakForeign && result.text.isNotEmpty) {
        await voice.speak(
          text: result.text,
          language: dst,
          speed: state.ttsSpeed,
        );
      }

      ads.recordCompletedTurn(isBusy: state.activeMic != ActiveMic.none);
    } catch (e) {
      state = state.copyWith(
        isTranslating: false,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> speakForeign({double? overrideSpeed}) async {
    if (state.foreignText.trim().isEmpty) return;
    await voice.speak(
      text: state.foreignText,
      language: state.foreignLang,
      speed: overrideSpeed ?? state.ttsSpeed,
    );
  }

  Future<void> speakPhrase(String text, AppLanguage lang) async {
    await voice.speak(text: text, language: lang, speed: state.ttsSpeed);
  }

  Future<bool> activateRewardedAdFree() async {
    return ads.showRewardedAdFree(
      onGranted: () => state = state.copyWith(adFreeActive: true),
    );
  }
}
