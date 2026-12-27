import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:sakar/core/translation_policy.dart';
import 'package:sakar/data/local_db.dart';
import 'package:sakar/data/phrasebook_repo.dart';
import 'package:sakar/data/translate_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('shared multilingual quantity and unit cases', () {
    final rows = jsonDecode(File('test/values.json').readAsStringSync()) as List;
    for (final row in rows) {
      expect(preservesValues(row[0], row[1]), row[2], reason: row.toString());
    }
  });
  test('detect script, never assume English for mixed or numeric text', () {
    expect(detectSource('ไทย'), 'th');
    expect(detectSource('日本語です'), 'ja');
    expect(detectSource('你好'), 'zh-Hans');
    expect(detectSource('မြန်မာ'), 'my');
    expect(detectSource('Hello'), 'en');
    expect(detectSource('123'), isNull);
    expect(detectSource('Hi ไทย'), isNull);
  });
  test('context fits UTF8 budget and keeps newest complete turn', () {
    final body = {'text': 'က' * 2000};
    final encoded = encodeTranslation(body, [
      {'source': 'ခ' * 2000, 'translated': 'ဂ' * 2000},
      {'source': 'ok', 'translated': 'yes'},
    ]);
    expect(utf8.encode(encoded).length, lessThanOrEqualTo(12288));
    expect(jsonDecode(encoded)['recentTurns'], hasLength(1));
  });
  test('offline requests never reach HTTP, even without a model', () async {
    var calls = 0;
    final api = TranslateApi(LocalDb(), MockClient((_) async {
      calls++;
      throw StateError('unexpected HTTP');
    }))..offlineOnly = true;
    for (final request in <Future Function()>[
      () => api.translate(text: 'Hello', from: 'en', to: 'my'),
      () => api.translateImage(imageBase64: 'x', from: 'th', to: 'my'),
      () => api.understandText(text: 'test'),
    ]) {
      await expectLater(request(), throwsA(isA<TranslateException>()));
    }
    expect(calls, 0);
  });
  test('phrasebook expands without missing language fields', () async {
    final phrases = (await PhrasebookRepo().load()).expand((c) => c.phrases);
    expect(phrases.map((p) => p.textFor('my')).toSet().length, greaterThanOrEqualTo(900));
    for (final p in phrases) {
      for (final code in ['my','en','th','ja','zh-Hans']) {
        expect(p.texts[code]?.trim(), isNot(isEmpty));
        expect(p.texts[code], isNot(contains('@')));
      }
    }
  });
}
