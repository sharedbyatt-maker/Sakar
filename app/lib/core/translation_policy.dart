import 'dart:convert';

bool preservesValues(String source, String output) {
  String digits(String text) {
    final normalized = text.replaceAllMapped(RegExp('[၀-၉๐-๙０-９]'), (m) {
      final n = m[0]!.codeUnitAt(0);
      return (n - (n >= 0xff10 ? 0xff10 : n >= 0x1040 ? 0x1040 : 0xe50)).toString();
    }).replaceAll('−', '-').replaceAllMapped(RegExp(r'(\d),(?=\d{3}(?:\D|$))'), (m) => m[1]!);
    final parts = RegExp(r'-?\d+(?:\.\d+)?').allMatches(normalized).map((m) => m[0]!).toList()..sort();
    return parts.join('|');
  }
  final numbers = digits(source);
  return output.trim().isNotEmpty && (numbers.isEmpty || numbers == digits(output)) &&
      [r'(String text) {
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

, '€', '£', '฿', '¥'].every((unit) => !source.contains(unit) || output.contains(unit));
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
