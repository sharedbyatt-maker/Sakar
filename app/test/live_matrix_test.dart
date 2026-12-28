import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakar/core/languages.dart';
import 'package:sakar/core/live_turn.dart';
import 'package:sakar/core/burmese_text.dart';
import 'package:sakar/core/translation_policy.dart';
import 'package:sakar/data/local_db.dart';
import 'package:sakar/data/translate_api.dart';
import 'package:sakar/services/ad_service.dart';
import 'package:sakar/services/offline_ai_service.dart';
import 'package:sakar/services/voice_service.dart';
import 'package:sakar/state/translator_controller.dart';

class _Voice extends VoiceService {
  late void Function(String, bool) result;
  late void Function(String) status;
  late void Function(String) fail;
  late String mic;
  int spoken = 0;
  String output = '';
  String locale = '';
  bool broken = false;
  @override
  bool get isListening => false;
  @override
  Future<void> stopSpeaking() async {}
  @override
  Future<void> stopListening() async {}
  @override
  Future<bool> startListening({required AppLanguage language,
      required void Function(String, bool) onResult,
      void Function(String)? onStatus, void Function(String)? onFailure,
      Duration pauseFor = const Duration(seconds: 2)}) async {
    mic = language.apiCode;
    result = onResult;
    status = onStatus!;
    fail = onFailure!;
    return true;
  }

  @override
  Future<void> speak({required String text, required AppLanguage language,
      double speed = 1, bool allowBurmeseIfAvailable = false,
      bool preferDevice = false}) async {
    spoken++;
    output = text;
    locale = language.apiCode;
    if (broken) throw StateError('no voice');
  }
}

class _Db extends LocalDb {
  @override
  Future<void> addHistory(HistoryItem item) async {}
  @override
  Future<String?> getCached(String from, String to, String text) async =>
      throw StateError('disk busy');
  @override
  Future<void> putCached(String from, String to, String text, String value) async =>
      throw StateError('disk full');
}

class _Model extends OfflineAiService {
  final routes = <String>[];
  String reply = '';
  @override
  Future<String?> translateOffline({required String text, required String from,
      required String to}) async {
    routes.add('$from>$to');
    return reply;
  }
}

void main() {
  final groups = jsonDecode(File('assets/data/patterns.json').readAsStringSync()) as List;
  const start = {'my':'ပြီးတော့','en':'because','th':'เพราะว่า','ja':'ので','zh-Hans':'因为'};
  test('turn boundaries, long speech, and safety checks', () {
    for (final value in start.values) {
      expect(LiveTurn.incomplete(value), isTrue);
    }
    final long = 'စကားပြော။日本語你好😀' * 100;
    expect(LiveTurn.speechChunks(long).join(), long);
    expect(BurmeseText.warmBurmese('ခရီးသည်။'), 'ခရီးသည်။');
    expect(preservesValues('฿၁,၂၃၄', '฿1,234'), isTrue);
    expect(preservesValues('฿๑๐', '10'), isFalse);
    expect(preservesValues('１０', '100'), isFalse);
  });

  testWidgets('live timeout, rate limit, recovery and private mode never share local results', (tester) async {
    final model = _Model()..reply = 'local';
    var requests = 0;
    final stalled = Completer<http.Response>();
    final api = TranslateApi(_Db(), MockClient((req) async {
      requests++;
      if (requests == 1) return stalled.future;
      if (requests == 2) return http.Response('{}', 429);
      return http.Response('{"translated":"remote"}', 200);
    }), model);
    Future<TranslateResult> send() => api.translate(text: 'မင်္ဂလာပါ', from: 'my', to: 'en', live: true);
    final first = send();
    await tester.pump();
    await tester.pump(const Duration(seconds: 8));
    expect((await first).fromOfflineAi, true);
    stalled.complete(http.Response('{"translated":"stale"}', 200));
    expect((await send()).text, 'local');
    expect((await send()).text, 'remote');
    api.privateMode = true;
    expect((await send()).text, 'local');
    expect(requests, 3);
  });

  test('each locale extends the continuation pause without confusing a Japanese greeting', () {
    for (final entry in start.entries) {
      final normal = LiveTurn.pauseFor(entry.key);
      expect(LiveTurn.pauseFor(entry.key, continuing: true), greaterThan(normal));
      expect(LiveTurn.incomplete(entry.value, entry.key), isTrue);
    }
    expect(LiveTurn.incomplete('こんにちは', 'ja'), isFalse);
    expect(LiveTurn.incomplete('I need to', 'en'), isTrue);
    expect(LiveTurn.incomplete('I need to', 'th'), isFalse);
    expect(LiveTurn.micError('unsupported_android', 'Thai', true), contains('Android 12'));
    expect(LiveTurn.micError('unsupported_engine', 'Thai', true), isNot(contains('Android 12')));
  });

  test('a changed amount in either offline stage is unsafe even when the final matches', () {
    expect(validOfflineRoute('၅၀၀ ဘတ်', '500 baht', '500 บาท'), isTrue);
    expect(validOfflineRoute('၅၀၀ ဘတ်', '50 baht', '500 บาท'), isFalse);
    expect(validOfflineRoute('၅၀၀ ဘတ်', '500 baht', '500円'), isFalse);
    expect(validOfflineRoute('၅၀၀ ဘတ်', null, '500 baht'), isTrue);
  });

  testWidgets('lost final retains preview and a new utterance cancels continuation expiry', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang':'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"OK"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;
    await ctrl.toggleLiveMode();
    voice.result('ဆိုင်ကို', false);
    voice.status('done');
    await tester.pump(const Duration(milliseconds: 1300));
    expect(ctrl.phase, TurnPhase.continuing);
    final oldFinal = voice.result;
    voice.status('speech');
    await tester.pump(const Duration(seconds: 5));
    expect(voice.spoken, 0);
    voice.result('သွားမယ်။', true);
    await tester.pump();
    expect(current.liveTranscript.single.sourceText, 'ဆိုင်ကို သွားမယ်။');
    await tester.pump(const Duration(milliseconds: 350));
    oldFinal('stale', true);
    expect(voice.mic, 'en');
    voice.fail('permission');
    await tester.pump();
    expect(current.liveModeActive, isFalse);
    expect(ctrl.phase, TurnPhase.paused);
    expect(voice.spoken, 1);
    ctrl.dispose();
  });

  for (final lang in AppLanguages.foreignLanguages) {
    for (final offline in [true, false]) {
      testWidgets('${lang.apiCode} offline=$offline 100 alternating turns in 30 simulated minutes', (tester) async {
        SharedPreferences.setMockInitialValues({'foreign_lang': lang.apiCode, 'offline_mode_only': offline});
        final db = _Db();
        final voice = _Voice();
        final model = _Model();
        final network = <Map<String, dynamic>>[];
        final api = TranslateApi(db, MockClient((req) async {
          network.add(jsonDecode(req.body) as Map<String, dynamic>);
          return http.Response.bytes(utf8.encode(jsonEncode({'translated':model.reply})), 200,
              headers: {'content-type':'application/json; charset=utf-8'});
        }), model);
        final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
        late TranslatorState current;
        ctrl.addListener((s) => current = s);
        await ctrl.ready;
        await ctrl.toggleLiveMode();
        final column = AppLanguages.foreignLanguages.indexOf(lang) + 1;
        for (int i = 0; i < 100; i++) {
          api.clearMemoryCache();
          final n = i ~/ 2;
          final group = groups[n % groups.length];
          String phrase(int j) => (group['templates'][n % 10][j] as String)
              .replaceAll('@', group['words'][n % 30][j] as String);
          final my = i.isEven;
          final src = my ? 'my' : lang.apiCode;
          final dst = my ? lang.apiCode : 'my';
          final words = '${phrase(my ? 0 : column)} $i.';
          model.reply = '${phrase(my ? column : 0)} $i.';
          expect(voice.mic, src);
          await tester.pump(Duration(milliseconds: n % 5 == 4 ? 15700 : 17000));
          final stale = voice.result;
          if (n % 5 == 0 || n % 5 == 1) {
            voice.fail(n % 5 == 0 ? 'no_match' : 'busy');
            await tester.pump(const Duration(milliseconds: 300));
            expect(voice.mic, src);
            stale('late', true);
          } else if (n % 5 == 2) {
            voice.result(start[src]!, true);
            await tester.pump();
            expect(ctrl.phase, TurnPhase.continuing);
            expect(voice.mic, src);
          }
          voice.broken = n % 5 == 3;
          if (n % 5 == 4) {
            voice.status('notListening');
            voice.result(words, false);
            await tester.pump(const Duration(milliseconds: 1300));
          } else {
            voice.result(words, false);
            voice.result(words, true);
            voice.result('duplicate', true);
          }
          await tester.pump();
          expect(voice.spoken, i + 1, reason: current.errorMessage);
          expect(voice.locale, dst);
          expect(voice.output, dst == 'my' ? BurmeseText.normalizeMyanmar(model.reply) : model.reply);
          final turn = current.liveTranscript.last;
          expect(turn.sourceText, n % 5 == 2 ? LiveTurn.join(start[src]!, words, src) : words);
          expect(turn.canShare, !offline);
          if (offline) {
            expect(model.routes.last, '$src>$dst');
            expect(network, isEmpty);
          } else {
            expect(network.last['live'], true);
            expect(network.last['from'], src);
            expect(network.last['to'], dst);
            expect((network.last['recentTurns'] as List? ?? []).length, i < 3 ? i : 3);
            expect(model.routes, isEmpty);
          }
          await tester.pump(Duration(milliseconds: n % 5 < 2 ? 700 : 1000));
          expect(voice.mic, dst);
          expect(current.liveModeActive, isTrue);
        }
        expect(current.liveTranscript.length, 40);
        voice.fail('busy');
        await ctrl.stopLiveMode();
        await tester.pump(const Duration(seconds: 2));
        expect(ctrl.phase, TurnPhase.idle);
        expect(current.activeMic, ActiveMic.none);
        ctrl.dispose();
      });
    }
  }

  testWidgets('manual EN mic stitches multiple Android segments until silence or stop tap', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"OK"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    // 1. Auto-commit after 2.6s silence following 3 stitched sentences.
    await ctrl.toggleMic(ActiveMic.foreign);
    voice.result('Hello my name is Aung.', true);
    await tester.pump();
    expect(ctrl.phase, TurnPhase.continuing);
    voice.result('I work at a factory in Bangkok.', true);
    await tester.pump();
    expect(ctrl.phase, TurnPhase.continuing);
    voice.result('I need to visit the hospital tomorrow.', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3600));
    expect(
      current.liveTranscript.single.sourceText,
      'Hello my name is Aung. I work at a factory in Bangkok. I need to visit the hospital tomorrow.',
    );

    // 2. Tapping Stop on manual mic commits already-captured stitched text immediately.
    await ctrl.toggleMic(ActiveMic.foreign);
    voice.result('First sentence.', true);
    await tester.pump();
    voice.result('Second sentence', false);
    await tester.pump();
    await ctrl.toggleMic(ActiveMic.foreign);
    await tester.pump();
    expect(current.liveTranscript.last.sourceText, 'First sentence. Second sentence');
    ctrl.dispose();
  });

  testWidgets('LIVE EN mid-sentence cut-off continues listening without conjunction', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"OK"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleLiveMode();
    voice.result('မင်္ဂလာပါ။', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(voice.mic, 'en');

    // Non-terminal cut-off with no trailing conjunction should keep listening on en.
    voice.result('I went to the market yesterday', true);
    await tester.pump();
    expect(ctrl.phase, TurnPhase.continuing);
    expect(voice.mic, 'en');
    voice.result('and bought some medicine.', true);
    await tester.pump();
    expect(current.liveTranscript.last.sourceText, 'I went to the market yesterday and bought some medicine.');
    await ctrl.stopLiveMode();
    await tester.pump(const Duration(milliseconds: 400));
    ctrl.dispose();
  });

  testWidgets('manual EN mic salvages partial text when Android fires recognition error', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"OK"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleMic(ActiveMic.foreign);
    voice.result('Please turn left at the next corner', false);
    voice.fail('recognition');
    await tester.pump();
    expect(ctrl.phase, TurnPhase.continuing);
    await tester.pump(const Duration(milliseconds: 3600));
    expect(current.liveTranscript.single.sourceText, 'Please turn left at the next corner');
    ctrl.dispose();
  });

  testWidgets('Google partial reset preserves earlier spoken sentences', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"OK"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleMic(ActiveMic.foreign);
    voice.result("It's possible to earn money from receipts, but I've already closed the bank account.", false);
    await tester.pump();
    // Simulate Android SpeechRecognizer resetting its partial buffer without emitting isFinal.
    voice.result('How much do I need to send?', false);
    await tester.pump();
    expect(
      current.foreignText,
      "It's possible to earn money from receipts, but I've already closed the bank account. How much do I need to send?",
    );
    await ctrl.toggleMic(ActiveMic.foreign);
    await tester.pump();
    expect(
      current.liveTranscript.single.sourceText,
      "It's possible to earn money from receipts, but I've already closed the bank account. How much do I need to send?",
    );
    ctrl.dispose();
  });

  testWidgets('tapping LIVE Stop translates already-captured speech instead of dropping it', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en'});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(db, MockClient((_) async => http.Response('{"translated":"Hello"}', 200)));
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleLiveMode();
    voice.result('မင်္ဂလာပါ', false);
    await tester.pump();
    await ctrl.toggleLiveMode();
    await tester.pump();
    expect(current.liveModeActive, isFalse);
    expect(current.foreignText, 'Hello');
    expect(current.liveTranscript.single.sourceText, 'မင်္ဂလာပါ');
    ctrl.dispose();
  });

  testWidgets('Simul mode stays listening on foreign language across consecutive turns', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en', 'simul_mode': true});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(
      db,
      MockClient((_) async => http.Response.bytes(
        utf8.encode(jsonEncode({'translated': 'မင်္ဂလာပါ။'})),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      )),
    );
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleLiveMode();
    expect(voice.mic, 'en');
    voice.result('First sentence.', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(voice.mic, 'en');
    voice.result('Second sentence.', true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(voice.mic, 'en');
    expect(current.liveTranscript.length, 2);
    await ctrl.stopLiveMode();
    ctrl.dispose();
  });

  testWidgets('liveSoundMuted silences TTS while updating live captions and reopening faster', (tester) async {
    SharedPreferences.setMockInitialValues({'foreign_lang': 'en', 'simul_mode': true, 'live_sound_muted': true});
    final db = _Db();
    final voice = _Voice();
    final api = TranslateApi(
      db,
      MockClient((_) async => http.Response.bytes(
        utf8.encode(jsonEncode({'translated': 'စမ်းသပ်ချက်။'})),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      )),
    );
    final ctrl = TranslatorController(api: api, db: db, voice: voice, ads: AdService());
    late TranslatorState current;
    ctrl.addListener((s) => current = s);
    await ctrl.ready;

    await ctrl.toggleLiveMode();
    voice.result('Test caption.', true);
    await tester.pump();
    expect(voice.spoken, 0);
    expect(current.myanmarText, 'စမ်းသပ်ချက်။');
    expect(current.liveTranscript.single.translatedText, 'စမ်းသပ်ချက်။');
    await tester.pump(const Duration(milliseconds: 120));
    expect(voice.mic, 'en');
    await ctrl.stopLiveMode();
    // Exiting LIVE with liveSoundMuted still persisted must NOT silence manual mode TTS.
    await ctrl.translateText(text: 'မင်္ဂလာပါ', fromMyanmar: true);
    await tester.pump();
    expect(voice.spoken, 1);
    ctrl.dispose();
  });

  test('matching dictionary entry is injected into glossary field on sentence translate', () async {
    Map<String, dynamic>? sentBody;
    final api = TranslateApi(
      _Db(),
      MockClient((req) async {
        sentBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{"translated":"I have OT today."}', 200);
      }),
    );
    api.dictionary['term:my:en:အချိန်ပို'] = 'OT';
    final res = await api.translate(
      text: 'ဒီနေ့ အချိန်ပို ရှိတယ်။',
      from: 'my',
      to: 'en',
    );
    expect(res.text, 'I have OT today.');
    expect(sentBody?['glossary'], [
      {'source': 'အချိန်ပို', 'target': 'OT'},
    ]);

    api.dictionary['term:en:my:OT'] = 'အချိန်ပို';
    sentBody = null;
    await api.translate(
      text: 'I stayed at a hotel, not work.',
      from: 'en',
      to: 'my',
    );
    expect(sentBody?['glossary'], isNull);

    sentBody = null;
    await api.translate(
      text: 'I have OT today.',
      from: 'en',
      to: 'my',
    );
    expect(sentBody?['glossary'], [
      {'source': 'OT', 'target': 'အချိန်ပို'},
    ]);
  });
}
