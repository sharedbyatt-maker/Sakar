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
  'twice': '2',
};
final _count = RegExp(r'\b(?:zero|one(?=\s+(?:hundred|thousand|million|person|time|item|baht|dollar|yen|kyat|kilogram)\b)|(?<![\s\S])one(?=[.!?]?$)|two|three|four|five|six|seven|eight|nine|ten|twice)\b|(?<!ဆယ့်)(?:တစ်(?=ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ဘတ်|ဒေါ်လာ|ကျပ်)|(?:သုည|နှစ်|သုံး|လေး|ငါး|ခြောက်|ခုနစ်|ရှစ်|ကိုး|တစ်ဆယ်)(?=ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ခါ|ခု|ယောက်|ကြိမ်|ဦး|ဘတ်|ဒေါ်လာ|ကျပ်))|(?<!สิบ)(?<!ร้อย)(?<!พัน)(?:ศูนย์|หนึ่ง|สอง|สาม|สี่|ห้า|หก|เจ็ด|แปด|เก้า|สิบ)(?=ร้อย|พัน|หมื่น|แสน|ล้าน|ครั้ง|คน|อัน|บาท|ชิ้น|ดอลลาร์)');
final _amount = RegExp(r'(?:@([a-z]+)@\s*)?(-?(?:\d{1,4}[:/.-]\d{1,2}[:/.-]\d{1,4}|\d{1,2}:\d{2}|\d+(?:\.\d+)?))(?:\s*@([a-z]+)@)?');

String _readCount(Match match) {
  const factors = {'十': 10, '百': 100, '千': 1000};
  final word = match[0]!;
  if (word.length > 15) return word.codeUnits.join(' ');
  var section = 0, total = 0, digit = 0;
  for (final ch in word.split('')) {
    final factor = factors[ch];
    if (ch == '万') {
      section += (total + digit == 0 ? 1 : total + digit) * 10000;
      total = digit = 0;
    } else if (factor != null) {
      total += (digit == 0 ? 1 : digit) * factor;
      digit = 0;
    } else {
      digit = digit * 10 + int.parse(_counts[ch] ?? '0');
    }
  }
  return (section + total + digit).toString();
}

String _values(String input) {
  var s = input.toLowerCase().replaceAll('@', ' ')
      .replaceAllMapped(RegExp('[၀-၉๐-๙０-９]'), (m) {
        final n = m[0]!.codeUnitAt(0);
        return (n - (n >= 0xff10 ? 0xff10 : n >= 0x1040 ? 0x1040 : 0xe50)).toString();
      }).replaceAll(RegExp('[−－]'), '-').replaceAll('，', ',').replaceAll('．', '.').replaceAll('：', ':')
      .replaceAllMapped(RegExp(r'(\d),(?=\d{3}(?:\D|$))'), (m) => m[1]!)
      .replaceAllMapped(RegExp(r'(?<!\d)(?:\+?\d{1,4}[ -])?\d{2,4}[ -]\d{3,4}[ -]\d{3,4}(?!\d)'), (m) => m[0]!.replaceAll(RegExp('[ -]'), ''))
      .replaceAllMapped(RegExp(r'(\d{1,2})[時时](\d{1,2})分'), (m) => "${m[1]}:${m[2]!.padLeft(2, '0')}")
      .replaceAllMapped(RegExp(r'(\d{4})年(\d{1,2})月(\d{1,2})日'),
          (m) => [m[1]!, m[2]!.padLeft(2, '0'), m[3]!.padLeft(2, '0')].join('-'))
      .replaceAllMapped(RegExp(r'(?<![\d.零〇一二两三四五六七八九十百千万])[零〇一二两三四五六七八九十百千万]+(?=人|名|个|回|次|円|元|つ|冊|枚|個|日元|人民币|美元|泰铢|公斤|公里)'), _readCount)
      .replaceAllMapped(_count, (m) => _counts[m[0]] ?? m[0]!);
  const places = {'hundred':2,'thousand':3,'million':6,'ရာ':2,'ထောင်':3,'သောင်း':4,'သိန်း':5,'သန်း':6,'ร้อย':2,'พัน':3,'หมื่น':4,'แสน':5,'ล้าน':6,'万':4};
  s = s.replaceAllMapped(RegExp(r'(?<![\d.])(\d+)(?:\.(\d+))?\s*(hundred\b|thousand\b|million\b|ရာ(?!ခိုင်)|ထောင်|သောင်း|သိန်း|သန်း|ร้อย|พัน|หมื่น|แสน|ล้าน|万)'), (m) {
    final n = places[m[3]]!;
    final digits = "${m[1]}${(m[2] ?? '').padRight(n, '0')}";
    final point = m[1]!.length + n;
    final whole = digits.substring(0, point).replaceFirst(RegExp(r'^0+(?=\d)'), '');
    return digits.length > point ? '$whole.${digits.substring(point)}' : whole;
  });
  for (final unit in _units.entries) {
    s = s.replaceAll(unit.value, '@${unit.key}@');
  }
  s = s.replaceAllMapped(RegExp(r'-\s*(@[a-z]+@)\s*(?=\d)'), (m) => '${m[1]}-');
  final plain = <String>[];
  final tokens = <String>[];
  for (final m in _amount.allMatches(s)) {
    final amount = m[2]!.replaceAllMapped(RegExp(r'(\.\d*?)0+$'), (m) => m[1]!)
        .replaceFirst(RegExp(r'\.$'), '');
    if (m[1] == null && m[3] == null) {
      plain.add(amount);
      continue;
    }
    tokens.add([m[1] ?? m[3] ?? '', amount,
      m[1] != null && m[3] != null && m[1] != m[3] ? m[3]! : ''].join('|'));
  }
  return "${plain.join(',')}:${(tokens..sort()).join(';')}";
}

bool preservesValues(String source, String output) {
  if (output.trim().isEmpty) return false;
  final a = _values(source), b = _values(output);
  if (a == b) return true;
  final article = RegExp('(?:တစ်ခု|တစ်ခါ|တစ်ယောက်|တစ်ကြိမ်|တစ်ဦး|一个|一つ|หนึ่งอัน)');
  final digit = RegExp('[0-9၀-၉๐-๙０-９]');
  return ((a == ':' && b == '1:') || (b == ':' && a == '1:')) &&
      (article.hasMatch(source) || article.hasMatch(output)) &&
      !digit.hasMatch(source) && !digit.hasMatch(output);
}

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
