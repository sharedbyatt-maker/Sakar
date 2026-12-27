enum TurnPhase { idle, listening, continuing, recovering, translating, speaking, switching, paused }

/// A platform final can be a recognizer boundary rather than a speaker change.
class LiveTurn {
  static final _unfinished = RegExp(
    r'(?:\b(?:and|because|would like to|going to|but|if|the|to|or)|'
    r'ပြီးတော့|လို့|နဲ့|ကို|ရင်|ဆိုရင်|ကတော့|တော့|'
    r'เพราะว่า|อยากจะ|แล้วก็|แต่|หรือ|ถ้า|'
    r'けれども|ですが|それから|ので|は|を|'
    r'因为|但是|如果|然后|我想要|[,…、，])$',
    caseSensitive: false,
  );

  static bool incomplete(String text) => _unfinished.hasMatch(text.trim());
  static bool terminal(String text) => RegExp(r'[။。!?！？.]$').hasMatch(text.trim());

  static String join(String first, String next, String language) {
    final a = first.trim();
    final b = next.trim();
    if (a.isEmpty || b.isEmpty) return a + b;
    final compact = ['ja', 'zh-Hans', 'th'].contains(language);
    final left = a.runes.toList();
    final right = b.runes.toList();
    // Require substantial overlap so repeated short replies and digits survive.
    for (var k = [left.length, right.length, 64].reduce((x,y) => x < y ? x : y);
        k >= (compact ? 4 : 8); k--) {
      final overlap = String.fromCharCodes(right.take(k));
      if (!RegExp(r'\d').hasMatch(overlap) && a.endsWith(overlap) &&
          (compact || overlap.contains(' '))) {
        final tail = String.fromCharCodes(right.skip(k));
        return a + tail;
      }
    }
    return compact ? '$a$b' : '$a $b';
  }

  static List<String> speechChunks(String text) {
    final chunks = <String>[];
    var buffer = '';
    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      buffer += ch;
      if ((buffer.length >= 80 && RegExp(r'[။。!?！？.\n]').hasMatch(ch)) ||
          (buffer.length >= 160 && ch.trim().isEmpty) || buffer.length >= 240) {
        if (buffer.trim().isNotEmpty) chunks.add(buffer.trim());
        buffer = '';
      }
    }
    if (buffer.trim().isNotEmpty) chunks.add(buffer.trim());
    return chunks;
  }
}
