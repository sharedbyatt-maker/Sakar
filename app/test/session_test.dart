import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakar/data/local_db.dart';
import 'package:sakar/data/translate_api.dart';
import 'package:sakar/services/ad_service.dart';
import 'package:sakar/services/voice_service.dart';
import 'package:sakar/state/translator_controller.dart';

class _Voice extends VoiceService {
  @override
  Future<void> stopSpeaking() async {}
  @override
  Future<void> stopListening() async {}
}

class _Db extends LocalDb {
  int saved = 0;
  @override
  Future<void> addHistory(HistoryItem item) async { saved++; }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a response after stop cannot mutate transcript or save history', () async {
    SharedPreferences.setMockInitialValues({});
    final db = _Db();
    final pending = Completer<http.Response>();
    final entered = Completer<void>();
    final api = TranslateApi(db, MockClient((_) {
      entered.complete();
      return pending.future;
    }));
    final ctrl = TranslatorController(api: api, db: db, voice: _Voice(), ads: AdService());
    late TranslatorState latest;
    ctrl.addListener((value) => latest = value);
    await ctrl.ready;
    ctrl.setContextMode(TranslateContext.medical);
    final task = ctrl.translateText(text: 'hello', fromMyanmar: false);
    await entered.future;
    await ctrl.stopLiveMode();
    pending.complete(http.Response('{"translated":"late"}', 200));
    await task;
    expect(latest.liveTranscript, isEmpty);
    expect(latest.isTranslating, isFalse);
    expect(db.saved, 0);
    ctrl.dispose();
  });
  test('dictionary preserves case, numbers and direction without network', () async {
    final api = TranslateApi(_Db())..privateMode = true;
    api.dictionary['term:en:my:Room 100000'] = 'အခန်း 100000';
    final result = await api.translate(text: 'Room 100000', from: 'en', to: 'my');
    expect(result.text, 'အခန်း 100000');
    await expectLater(api.translate(text: 'room 100000', from: 'en', to: 'my'),
      throwsA(isA<TranslateException>()));
  });
}
