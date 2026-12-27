import 'package:flutter_test/flutter_test.dart';
import 'package:sakar/core/burmese_text.dart';

void main() {
  group('BurmeseText', () {
    test('spoken endings never rewrite common nouns', () {
      for (final text in ['ခရီးသည်။', 'ကုန်သည်', 'ဧည့်သည်', 'ဝယ်သူသည် ခရီးသည်။']) {
        expect(BurmeseText.warmBurmese(text), text);
      }
    });
    test('warmBurmese softens sentence-final written endings cleanly', () {
      expect(
        BurmeseText.warmBurmese('နေကောင်းပါသည်။'),
        'နေကောင်းပါတယ်။',
      );
      expect(
        BurmeseText.warmBurmese('မိုးရွာသည်။'),
        'မိုးရွာပါတယ်။',
      );
      expect(
        BurmeseText.warmBurmese('သူသည် ကျောင်းသားဖြစ်သည်'),
        'သူသည် ကျောင်းသားဖြစ်ပါတယ်',
      );
    });

    test('normalizeMyanmar fixes combining mark order and spaces', () {
      expect(
        BurmeseText.normalizeMyanmar('စမ်း\u103a\u1037   သပ်'),
        'စမ်း\u1037\u103a သပ်',
      );
    });

    test('collapseRepetitions collapses ASR hallucination loops', () {
      expect(
        BurmeseText.collapseRepetitions('ဟယ်လို ဟယ်လို ဟယ်လို ဟယ်လို '),
        'ဟယ်လို',
      );
    });
  });
}
