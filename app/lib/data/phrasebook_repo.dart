import 'dart:convert';
import 'package:flutter/services.dart';

class PhraseItem {
  final Map<String, String> texts;
  const PhraseItem(this.texts);

  String textFor(String apiCode) => texts[apiCode] ?? texts['en'] ?? '';
}

class PhraseCategory {
  final String id;
  final String titleMy;
  final String icon;
  final List<PhraseItem> phrases;

  const PhraseCategory({
    required this.id,
    required this.titleMy,
    required this.icon,
    required this.phrases,
  });
}

/// Loads local 5-language Quick Phrasebook JSON ($0 API, works offline too).
class PhrasebookRepo {
  List<PhraseCategory>? _cached;

  Future<List<PhraseCategory>> load() async {
    if (_cached != null) return _cached!;
    final raw = await rootBundle.loadString('assets/data/phrasebook.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['categories'] as List<dynamic>).map((cat) {
      final c = cat as Map<String, dynamic>;
      final phrases = (c['phrases'] as List<dynamic>).map((p) {
        final pm = (p as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, v.toString()),
        );
        return PhraseItem(pm);
      }).toList();
      return PhraseCategory(
        id: c['id'] as String,
        titleMy: c['titleMy'] as String,
        icon: c['icon'] as String,
        phrases: phrases,
      );
    }).toList();
    final patterns = jsonDecode(await rootBundle.loadString('assets/data/patterns.json')) as List;
    const codes = ['my', 'en', 'th', 'ja', 'zh-Hans'];
    for (final group in patterns.cast<Map<String, dynamic>>()) {
      final words = group['words'] as List;
      final templates = group['templates'] as List;
      list.add(PhraseCategory(
        id: 'patterns-${list.length}', titleMy: group['title'] as String,
        icon: 'translate',
        phrases: [
          for (final template in templates)
            for (final word in words)
              PhraseItem({
                for (var i = 0; i < codes.length; i++)
                  codes[i]: (template[i] as String).replaceFirst('@', word[i] as String),
              }),
        ],
      ));
    }
    _cached = list;
    return list;
  }
}
