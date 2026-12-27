/// Burmese text normalization, spoken-style polish, and ASR repetition guard
/// ported from kowinhtike/myanmar-live-translator (MIT).
class BurmeseText {
  static final RegExp _writtenEndingRe = RegExp(r'(ပါ|ဖြစ်|ရှိ|လို|သွား|လာ|စား|သောက်|ရွာ|ရ|လုပ်|ပေး|နေ|ပြော)သည်(\s*။|\s*$)');
  static final RegExp _repeatUnitRe = RegExp(r'([\s\S]{2,40}?)(?:\s*\1){2,}');
  static final RegExp _wsRe = RegExp(r'[ \t]+');

  /// Normalize common Myanmar Unicode combining-mark ordering variants.
  static String normalizeMyanmar(String text) {
    return text
        .replaceAll('\u103a\u1037', '\u1037\u103a')
        .replaceAll('\u1036\u102f', '\u102f\u1036')
        .replaceAll(_wsRe, ' ')
        .trim();
  }

  /// Soften formal written sentence endings ("သည်။" / "ပါသည်။" -> "ပါတယ်။")
  /// for natural conversational subtitles.
  static String warmBurmese(String text) {
    if (text.isEmpty) return text;
    return text.replaceAllMapped(
      _writtenEndingRe,
      (m) => "${m.group(1) == 'ပါ' ? '' : m.group(1)}ပါတယ်${m.group(2) ?? ''}",
    );
  }

  /// Collapse repeated ASR hallucination loops before calling the API.
  static String collapseRepetitions(String text, {int maxPasses = 3}) {
    var current = text.trim();
    for (var i = 0; i < maxPasses; i++) {
      final updated = current
          .replaceAllMapped(_repeatUnitRe, (m) => m.group(1) ?? '')
          .replaceAll(_wsRe, ' ')
          .trim();
      if (updated == current) break;
      current = updated;
    }
    return current;
  }
}
