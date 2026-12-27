import 'dart:convert';

// Keep in sync with backend/src/policy.ts and the shared regression corpus.
final _units = <String, RegExp>{
  'thb': RegExp(r'(?<![a-z@])(?:฿|thb|baht|ဘတ်|บาท|バーツ|泰铢)(?![a-z@])'),
  'mmk': RegExp(r'(?<![a-z@])(?:mmk|kyats?|ကျပ်|チャット|缅币|จ๊าต)(?![a-z@])'),
  'usd': RegExp(r'(?<![a-z@])(?:us\$|usd|us dollars?|အမေရိကန်ဒေါ်လာ|ดอลลาร์สหรัฐ|米ドル|美元)(?![a-z@])'),
  'dollar': RegExp(r'(?<![a-z@])(?:\$|dollars?|ဒေါ်လာ|ดอลลาร์|ドル)(?![a-z@])'),
  'jpy': RegExp(r'(?<![a-z@])(?:jpy|yen|ယန်း|เยน|円|日元)(?![a-z@])'),
  'cny': RegExp(r'(?<![a-z@])(?:cny|rmb|yuan|ယွမ်|หยวน|元|人民币)(?![a-z@])'),
  'ambiguous': RegExp(r'(?<![a-z@])(?:¥|￥)(?![a-z@])'),
  'eur': RegExp(r'(?<![a-z@])(?:€|euros?|eur|ယူရို|ยูโร|ユーロ|欧元)(?![a-z@])'),
  'gbp': RegExp(r'(?<![a-z@])(?:£|gbp|pounds?|ပေါင်စတာလင်|ปอนด์|ポンド|英镑)(?![a-z@])'),
  'kg': RegExp(r'(?<![a-z@])(?:kg|kilograms?|ကီလိုဂရမ်|กิโลกรัม|公斤|キログラム)(?![a-z@])'),
  'km': RegExp(r'(?<![a-z@])(?:km|kilomet(?:er|re)s?|ကီလိုမီတာ|กิโลเมตร|公里|キロメートル)(?![a-z@])'),
  'percent': RegExp(r'(?<![a-z@])(?:%|％|percent|ရာခိုင်နှုန်း|เปอร์เซ็นต์|パーセント)(?![a-z@])'),
};
final _counts = <String, String>{
  for (final row in [
    'zero one two three four five six seven eight nine ten',
    'သုည တစ် နှစ် သုံး လေး ငါး ခြောက် ခုနစ် ရှစ် ကိုး တစ်ဆယ်',
    'ศูนย์ หนึ่ง สอง สาม สี่ ห้า หก เจ็ด แปด เก้า สิบ',
    '零 一 二 三 四 五 六 七 八 九 十',
  ])
    for (final entry in row.split(' ').asMap().entries) entry.value: entry.key.toString(),
  '两': '2',
};
final _count = RegExp(r'\b(?:zero|one(?=\s+(?:person|time|item|baht|dollar|yen|kyat|kilogram)\b)|(?<![\s\S])one(?=[.!?]?$)|two|three|four|five|six|seven|eight|nine|ten)\b|(?<!ဆယ့်)(?:သုည|တစ်|နှစ်|သုံး|လေး|ငါး|ခြောက်|ခုနစ်|ရှစ်|ကိုး|တစ်ဆယ်)(?=ခါ|ခု|ယောက်|ကြိမ်|ဦး|ဘတ်|ဒေါ်လာ|ကျပ်)|(?<!สิบ)(?<!ร้อย)(?<!พัน)(?:ศูนย์|หนึ่ง|สอง|สาม|สี่|ห้า|หก|เจ็ด|แปด|เก้า|สิบ)(?=ครั้ง|คน|อัน|บาท|ชิ้น|ดอลลาร์)|(?<![零一二三四五六七八九十百千万])(?:零|一|二|三|四|五|六|七|八|九|十|两)(?=人|名|个|回|次|円|元|つ|冊|枚|個)');
final _amount = RegExp(r'(?:@([a-z]+)@\s*)?(-?(?:\d{1,4}[:/.-]\d{1,2}[:/.-]\d{1,4}|\d{1,2}:\d{2}|\d+(?:\.\d+)?))(?:\s*@([a-z]+)@)?');

String _values(String input) {
  var s = input.toLowerCase().replaceAll('@', ' ')
      .replaceAllMapped(RegExp('[၀-၉๐-๙０-９]'), (m) {
        final n = m[0]!.codeUnitAt(0);
        return (n - (n >= 0xff10 ? 0xff10 : n >= 0x1040 ? 0x1040 : 0xe50)).toString();
      }).replaceAll(RegExp('[−－]'), '-').replaceAll('，', ',').replaceAll('．', '.').replaceAll('：', ':')
      .replaceAllMapped(RegExp(r'(\d),(?=\d{3}(?:\D|$))'), (m) => m[1]!)
      .replaceAllMapped(_count, (m) => _counts[m[0]] ?? m[0]!);
  for (final unit in _units.entries) {
    s = s.replaceAll(unit.value, '@' + unit.key + '@');
  }
  final tokens = <String>[];
  for (final m in _amount.allMatches(s)) {
    final amount = m[2]!.replaceAllMapped(RegExp(r'(\.\d*?)0+$'), (m) => m[1]!)
        .replaceFirst(RegExp(r'\.$'), '');
    tokens.add([m[1] ?? m[3] ?? '', amount,
      m[1] != null && m[3] != null && m[1] != m[3] ? m[3]! : ''].join('|'));
  }
  return (tokens..sort()).join(';');
}

bool preservesValues(String source, String output) =>
    output.trim().isNotEmpty && _values(source) == _values(output);

String? detectSource(String text) {
  final scripts = {
    'th': RegExp(r'[\u0e01-\u0e4e]'),
    'my': RegExp(r'[\u1000-\u102a]'),
    'ja': RegExp(r'[\u3041-\u30ff]'),
    'zh-Hans': RegExp(r'[\u3400-\u9fff]'),
    'en': RegExp('[a-zA-Z]'),
  };
  final hits = scripts.keys.where((key) => scripts[key]!.hasMatch(text)).toSet();
  if (hits.contains('ja')) hits.remove('zh-Hans');
  return hits.length == 1 ? hits.single : null;
}

String encodeTranslation(Map<String, dynamic> body, List<Map<String, String>> history) {
  final recent = <Map<String, String>>[];
  for (final turn in history.reversed.take(3)) {
    final next = [turn, ...recent];
    if (utf8.encode(jsonEncode({...body, 'recentTurns': next})).length > 12288) break;
    recent.insert(0, turn);
  }
  return jsonEncode({...body, if (recent.isNotEmpty) 'recentTurns': recent});
}
