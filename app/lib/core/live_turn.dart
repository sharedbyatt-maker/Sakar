enum TurnPhase { idle, listening, continuing, recovering, translating, speaking, switching, paused }

/// A platform final can be a recognizer boundary rather than a speaker change.
class LiveTurn {
  // Conservative end-of-clause hints. Avoid treating greetings like こんにちは
  // or a standalone reply as a request for another segment.
  static final _tails = <String, RegExp>{
    'en': RegExp(r'\b(and|because|would like to|going to|but|if|the|to|or|when|with|from|between|I need to)$', caseSensitive: false),
    'my': RegExp(r'(ပြီးတော့|လို့|နဲ့|ကို|ရင်|ဆိုရင်|ကတော့|တော့|ပြီးရင်|ဘာလို့လဲဆိုတော့|တဲ့အခါ)$'),
    'th': RegExp(r'(เพราะว่า|อยากจะ|แล้วก็|แต่|หรือ|ถ้า|เพื่อที่จะ|เนื่องจาก)$'),
    'ja': RegExp(r'(けれども|ですが|それから|なので|ので|を|について|けど|ならば)$'),
    'zh-Hans': RegExp(r'(因为|但是|如果|然后|我想要|所以|虽然|或者|为了)$'),
  };

  static bool incomplete(String text, [String? language]) {
    final s = text.trim();
    if (RegExp(r'[…、，,]$').hasMatch(s)) return true;
    if (language == null) return _tails.values.any((re) => re.hasMatch(s));
    return _tails[language]?.hasMatch(s) ?? false;
  }

  static Duration pauseFor(String language, {bool continuing = false}) {
    const base = {'en': 2600, 'th': 2900, 'ja': 3000, 'zh-Hans': 2700, 'my': 3100};
    return Duration(milliseconds: (base[language] ?? 2800) + (continuing ? 450 : 0));
  }

  /// Grace window while waiting to see if the speaker continues after an early
  /// platform recognizer segment boundary.
  static Duration continuationGrace(String language, {required bool live}) {
    if (live) return const Duration(milliseconds: 1800);
    return const Duration(milliseconds: 2600);
  }

  static String micError(String? reason, String name, bool offline) {
    if (reason?.contains('permission') == true) return 'မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။';
    if (reason == 'unsupported_android') {
      return '$name အသံကို အော့ဖ်လိုင်းဖမ်းရန် Android 12 နှင့်အထက် လိုအပ်ပါသည်။ အွန်လိုင်းမုဒ်ဖြင့် သုံးနိုင်ပါသည်။';
    }
    if (reason == 'unsupported_engine') return 'ဤဖုန်းတွင် အော့ဖ်လိုင်း အသံဖမ်းစနစ် မရှိပါ။';
    if (reason?.contains('language_unavailable') == true) {
      return '$name အသံဖမ်းဘာသာစကားကို ဖုန်းဆက်တင်တွင် ဒေါင်းလုဒ်လုပ်ထားခြင်း ရှိမရှိ စစ်ပါ။';
    }
    if (reason?.contains('language_not_supported') == true) return 'ဤဖုန်း၏ အသံဖမ်းစနစ်က $name ဘာသာကို မထောက်ပံ့ပါ။';
    if (offline && reason == 'unsupported') return '$name အော့ဖ်လိုင်း အသံဖမ်းစနစ် မရပါ။';
    return 'အသံသေချာမကြားရပါ။ မိုက်ကို ပြန်နှိပ်ပါ။';
  }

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
      final matches = language == 'en'
          ? a.toLowerCase().endsWith(overlap.toLowerCase())
          : a.endsWith(overlap);
      if (!RegExp(r'[0-9၀-၉๐-๙０-９]').hasMatch(overlap) && matches &&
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
