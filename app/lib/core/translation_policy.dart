import 'dart:convert';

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
