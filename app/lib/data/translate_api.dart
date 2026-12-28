import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';
import '../core/burmese_text.dart';
import '../services/offline_ai_service.dart';
import '../core/translation_policy.dart';
import 'local_db.dart';

class TranslateResult {
  final String text;
  final bool fromCache;
  final bool fromOfflineAi;
  final String? engine;
  final String? pronunciation;
  final String? detectedLang;

  const TranslateResult({
    required this.text,
    required this.fromCache,
    this.fromOfflineAi = false,
    this.engine,
    this.pronunciation,
    this.detectedLang,
  });
}

class OcrTranslateResult {
  final String extracted;
  final String translated;
  final String? detectedLang;

  const OcrTranslateResult({
    required this.extracted,
    required this.translated,
    this.detectedLang,
  });
}

class UnderstandResult {
  final String summary;
  final List<String> actions;
  final String deadline;
  final List<String> warnings;
  final String disclaimer;

  const UnderstandResult({
    required this.summary,
    required this.actions,
    required this.deadline,
    required this.warnings,
    required this.disclaimer,
  });
}

class TranslateException implements Exception {
  final String message;
  const TranslateException(this.message);

  @override
  String toString() => message;
}

/// Multi-layer cache-first translation client:
/// L1 in-memory LRU (100 entries) -> L2 SQLite LRU (2000 entries)
/// -> Cloudflare Worker Edge Cache -> KV Cache -> Azure Translator F0.
class TranslateApi {
  static const int _maxMemoryEntries = 100;

  final dictionary = <String, String>{};
  bool offlineOnly = false;
  bool privateMode = false;
  void _requireCloud() {
    if (offlineOnly || privateMode) {
      throw const TranslateException('ဤလုပ်ဆောင်ချက်အတွက် အွန်လိုင်းမုဒ် လိုအပ်ပါတယ်။');
    }
  }

  final LocalDb _db;
  final http.Client _client;
  final OfflineAiService? _offlineAi;
  final LinkedHashMap<String, String> _memoryCache = LinkedHashMap();
  final Map<String, Future<TranslateResult>> _inFlight = {};

  TranslateApi(this._db, [http.Client? client, this._offlineAi])
      : _client = client ?? http.Client();

  String _cacheKey(String from, String to, String cleaned) =>
      '$from|$to|$cleaned';

  void _rememberInMemory(String key, String translated) {
    _memoryCache.remove(key);
    _memoryCache[key] = translated;
    if (_memoryCache.length > _maxMemoryEntries) {
      _memoryCache.remove(_memoryCache.keys.first);
    }
  }

  Future<String?> _readCache(String from, String to, String text) async {
    try {
      return await _db.getCached(from, to, text).timeout(const Duration(milliseconds: 250));
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(String from, String to, String text, String result) async {
    if (privateMode) return;
    try {
      await _db.putCached(from, to, text, result);
    } catch (_) {
      // A full disk must not interrupt a live conversation.
    }
  }

  void clearMemoryCache() {
    _memoryCache.clear();
  }

  List<Map<String, String>> _matchingGlossary(String from, String to, String text) {
    if (dictionary.isEmpty || text.isEmpty) return const [];
    final prefix = from == 'auto' ? null : 'term:$from:$to:';
    final suffix = ':$to:';
    final asciiRe = RegExp(r'^[\x00-\x7F]+$');
    final matches = <Map<String, String>>[];
    for (final entry in dictionary.entries) {
      if (matches.length >= 12) break;
      final k = entry.key;
      final target = entry.value.trim();
      if (target.isEmpty) continue;
      String? source;
      if (prefix != null) {
        if (k.startsWith(prefix)) {
          source = k.substring(prefix.length).trim();
        }
      } else if (k.startsWith('term:')) {
        final idx = k.indexOf(suffix, 5);
        if (idx > 5) {
          source = k.substring(idx + suffix.length).trim();
        }
      }
      if (source == null || source.isEmpty) continue;
      final isLatin = from == 'en' || asciiRe.hasMatch(source);
      final hit = isLatin
          ? RegExp(
              '(?<![A-Za-z0-9_])${RegExp.escape(source)}(?![A-Za-z0-9_])',
              caseSensitive: false,
            ).hasMatch(text)
          : text.contains(source);
      if (hit) {
        matches.add({'source': source, 'target': target});
      }
    }
    return matches;
  }

  Future<TranslateResult> translate({
    required String text,
    required String from,
    required String to,
    String context = 'daily',
    String tone = 'polite',
    String speakerGender = 'male',
    bool includePronunciation = false,
    bool spokenBurmese = true,
    bool forceOffline = false,
    bool live = false,
    List<Map<String, String>> recentTurns = const [],
  }) async {
    final cleaned = BurmeseText.normalizeMyanmar(text);
    forceOffline = forceOffline || offlineOnly || privateMode;
    if (cleaned.isEmpty) {
      return const TranslateResult(text: '', fromCache: true);
    }
    if (from == to) {
      return TranslateResult(text: cleaned, fromCache: true);
    }

    final exact = dictionary['term:$from:$to:$cleaned'];
    if (exact != null && exact.isNotEmpty && preservesValues(cleaned, exact)) {
      return TranslateResult(text: exact, fromCache: false, engine: 'Dictionary');
    }
    final glossary = _matchingGlossary(from, to, cleaned);
    final pronFlag = includePronunciation && to != 'my' ? 'p1' : 'p0';
    final spFlag = (to == 'my' && !spokenBurmese) ? 'w1' : 's1';
    final key = _cacheKey(
      'v5:$from:$context:$tone:$speakerGender:$pronFlag:$spFlag',
      to,
      cleaned,
    );

    if (forceOffline || recentTurns.isNotEmpty || context == 'medical' || glossary.isNotEmpty) {
      return _translateUncached(key: key, cleaned: cleaned, from: from, to: to,
        context: context, tone: tone, speakerGender: speakerGender,
        includePronunciation: includePronunciation, spokenBurmese: spokenBurmese,
        forceOffline: forceOffline, live: live, recentTurns: recentTurns,
        glossary: glossary);
    }

    // 1. L1 In-memory LRU cache (0 ms, 0 disk, 0 network)
    if (!forceOffline) {
      final memHit = _memoryCache.remove(key);
      if (memHit != null && memHit.isNotEmpty) {
        _memoryCache[key] = memHit;
        return _decodeCached(memHit);
      }
    }

    // 2. Deduplicate identical in-flight network requests
    final requestKey = '$key:live=$live';
    final existing = _inFlight[requestKey];
    if (existing != null) {
      return existing;
    }

    final future = _translateUncached(
      key: key,
      cleaned: cleaned,
      from: from,
      to: to,
      context: context,
      tone: tone,
      speakerGender: speakerGender,
      includePronunciation: includePronunciation,
      spokenBurmese: spokenBurmese,
      forceOffline: forceOffline, live: live,
      recentTurns: recentTurns,
      glossary: glossary,
    );
    _inFlight[requestKey] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(requestKey);
    }
  }

  TranslateResult _decodeCached(String raw) {
    if (raw.startsWith('{')) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        return TranslateResult(
          text: (m['t'] as String? ?? '').trim(),
          pronunciation: m['p'] as String?,
          detectedLang: m['d'] as String?,
          fromCache: true,
        );
      } catch (_) {}
    }
    return TranslateResult(text: raw, fromCache: true);
  }

  Future<TranslateResult> _translateUncached({
    required String key,
    required String cleaned,
    required String from,
    required String to,
    required String context,
    required String tone,
    required String speakerGender,
    required bool includePronunciation,
    required bool spokenBurmese,
    required bool forceOffline,
    required bool live,
    required List<Map<String, String>> recentTurns,
    List<Map<String, String>> glossary = const [],
  }) async {
    final pronFlag = includePronunciation && to != 'my' ? 'p1' : 'p0';
    final spFlag = (to == 'my' && !spokenBurmese) ? 'w1' : 's1';
    final dbFromKey = 'v5:$from:$context:$tone:$speakerGender:$pronFlag:$spFlag';

    // 3. L2 Local SQLite cache (0 network, $0 quota)
    final skipLocal = privateMode || context == 'medical';
    final cacheable = !forceOffline &&
        context != 'medical' &&
        recentTurns.isEmpty &&
        glossary.isEmpty;
    final localHit = cacheable ? await _readCache(dbFromKey, to, cleaned) : null;
    if (localHit != null && localHit.isNotEmpty) {
      _rememberInMemory(key, localHit);
      return _decodeCached(localHit);
    }

    // 3b. Explicit Offline-Only Mode -> run on-device model directly (isolated cache!)
    if (forceOffline || offlineOnly || privateMode) {
      final offline = await _tryOfflineTranslate(skipLocal: skipLocal,
        cleaned: cleaned,
        from: from,
        to: to,
        spokenBurmese: spokenBurmese,
        spFlag: spFlag,
      );
      if (offline != null) return offline;
      throw const TranslateException(
        'Offline ဘာသာပြန် Pack မဒေါင်းရသေးပါ — ဆက်တင်ထဲတွင် ဒေါင်းလုဒ်လုပ်ပါ။',
      );
    }

    // 4. Cloudflare Worker edge proxy -> Edge/KV cache -> Gemini / SEA-LION
    final uri = Uri.parse('${AppConfig.workerBaseUrl}/v1/translate');
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'X-App-Token': AppConfig.appApiToken,
            },
            body: encodeTranslation({
              if (live) 'live': true,
              'text': cleaned,
              'from': from,
              'to': to,
              'context': context,
              'tone': tone,
              'speakerGender': speakerGender,
              'includePronunciation': includePronunciation,
              'spokenBurmese': spokenBurmese,
              if (glossary.isNotEmpty) 'glossary': glossary,
            }, recentTurns),
          )
          .timeout(
            live
                ? (cleaned.length > 120
                    ? const Duration(seconds: 14)
                    : const Duration(seconds: 8))
                : AppConfig.apiTimeout,
          );
    } catch (_) {
      final fallback = await _tryOfflineTranslate(skipLocal: skipLocal,
        cleaned: cleaned,
        from: from,
        to: to,
        spokenBurmese: spokenBurmese,
        spFlag: spFlag,
      );
      if (fallback != null) return fallback;
      throw const TranslateException(
        'အင်တာနက်ချိတ်ဆက်မှု မရပါ — ကွန်ရက်ပြန်စစ်ပါ။',
      );
    }

    if ([429, 502, 503, 504].contains(response.statusCode) ||
        (response.statusCode == 422 && response.body.contains('value_mismatch'))) {
      final fallback = await _tryOfflineTranslate(skipLocal: skipLocal,cleaned: cleaned, from: from,
        to: to, spokenBurmese: spokenBurmese, spFlag: spFlag);
      if (fallback != null) return fallback;
    }
    if (response.statusCode == 422) {
      throw const TranslateException('ဂဏန်း၊ အချိန် သို့မဟုတ် ငွေပမာဏ မကိုက်ညီပါ။ မူရင်းကို စစ်ပြီး ပြန်ပြောပါ။');
    }
    if (response.statusCode == 400 || response.statusCode == 413) {
      throw const TranslateException(
        'စာသား ရှည်လွန်းပါသည် — အများဆုံး စာလုံး ၂၀၀၀ အထိသာ ဘာသာပြန်နိုင်ပါသည်။',
      );
    }
    if (response.statusCode == 429 && response.body.contains('monthly_quota_reached')) {
      throw const TranslateException('လစဉ်သုံးစွဲခွင့် ပြည့်သွားပါပြီ။ Offline Mode ကို သုံးနိုင်ပါတယ်။');
    }
    if (response.statusCode == 429) {
      throw const TranslateException(
        'တစ်မိနစ်အတွင်း အကြိမ်ရေ များနေပါသည် — ခဏစောင့်ပြီး ပြန်စမ်းပါ။',
      );
    }
    if (response.statusCode == 503) {
      throw const TranslateException(
        'ဝန်ဆောင်မှု ခေတ္တမရပါ။ နောက်မှ ပြန်စမ်းပါ။',
      );
    }
    if (response.statusCode != 200) {
      throw TranslateException('ဘာသာပြန်မရပါ (HTTP ${response.statusCode})');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    var translated = (map['translated'] as String? ?? '').trim();
    final pronunciation = (map['pronunciation'] as String?)?.trim();
    final detectedLang = (map['detectedLang'] as String?)?.trim();
    if (to == 'my') {
      translated = BurmeseText.normalizeMyanmar(translated);
      if (spokenBurmese) {
        translated = BurmeseText.warmBurmese(translated);
      }
    }

    if (!preservesValues(cleaned, translated)) {
      throw const TranslateException('ဘာသာပြန်စာ မပြည့်စုံပါ။ ပြန်စမ်းပါ။');
    }
    if (cacheable && !privateMode && map['fallback'] != true && translated.isNotEmpty) {
      final encoded = jsonEncode({
        't': translated,
        if (pronunciation != null && pronunciation.isNotEmpty) 'p': pronunciation,
        if (detectedLang != null && detectedLang.isNotEmpty) 'd': detectedLang,
      });
      _rememberInMemory(key, encoded);
      unawaited(_writeCache(dbFromKey, to, cleaned, encoded));
    }
    return TranslateResult(
      text: translated,
      pronunciation: (pronunciation != null && pronunciation.isNotEmpty)
          ? pronunciation
          : null,
      detectedLang: (detectedLang != null && detectedLang.isNotEmpty)
          ? detectedLang
          : null,
      engine: map['fallback'] == true ? 'Fallback' : 'Online AI',
      fromCache: map['cached'] == true,
    );
  }

  Future<TranslateResult?> _tryOfflineTranslate({
    required bool skipLocal,
    required String cleaned,
    required String from,
    required String to,
    required bool spokenBurmese,
    required String spFlag,
  }) async {
    final ai = _offlineAi;
    if (ai == null) return null;
    final src = from == 'auto' ? detectSource(cleaned) : from;
    if (src == null || src == to) {
      throw const TranslateException('မူရင်းဘာသာစကားကို ရွေးပေးပါ။');
    }
    // Keep offline translations in a separate cache namespace so they never overwrite
    // online Gemini results (which include pronunciation, context, and tone).
    final offlineDbKey = 'offline:v4:$src:$spFlag';
    final offlineMemKey = _cacheKey(offlineDbKey, to, cleaned);

    if (!skipLocal && !privateMode) {
      final memHit = _memoryCache.remove(offlineMemKey);
      if (memHit != null && memHit.isNotEmpty) {
        _memoryCache[offlineMemKey] = memHit;
        final cached = _decodeCached(memHit);
        return TranslateResult(
          text: cached.text,
          detectedLang: src,
          fromCache: true,
          fromOfflineAi: true,
        );
      }
      final localHit = await _readCache(offlineDbKey, to, cleaned);
      if (localHit != null && localHit.isNotEmpty) {
        _rememberInMemory(offlineMemKey, localHit);
        final cached = _decodeCached(localHit);
        return TranslateResult(
          text: cached.text,
          detectedLang: src,
          fromCache: true,
          fromOfflineAi: true,
        );
      }
    }

    String? out;
    try {
      out = await ai.translateOffline(text: cleaned, from: src, to: to);
    } on OfflineValueMismatch {
      throw const TranslateException('အော့ဖ်လိုင်း ဘာသာပြန်ရာတွင် ဂဏန်း သို့မဟုတ် ယူနစ် မကိုက်ညီပါ။ မူရင်းကို ပြန်စစ်ပါ။');
    }
    if (out == null || out.trim().isEmpty) return null;
    if (to == 'my') {
      out = BurmeseText.normalizeMyanmar(out);
      if (spokenBurmese) {
        out = BurmeseText.warmBurmese(out);
      }
    }
    if (!preservesValues(cleaned, out)) {
      throw const TranslateException('ကိန်းဂဏန်း သို့မဟုတ် ငွေကြေး မကိုက်ညီပါ။ မူရင်းကို ပြန်စစ်ပါ။');
    }
    if (skipLocal || privateMode) {
      return TranslateResult(
        text: out,
        fromCache: false,
        fromOfflineAi: true,
        detectedLang: src,
      );
    }
    final encoded = jsonEncode({'t': out});
    _rememberInMemory(offlineMemKey, encoded);
    unawaited(_writeCache(offlineDbKey, to, cleaned, encoded));
    return TranslateResult(
      text: out,
      detectedLang: src,
      fromCache: false,
      fromOfflineAi: true,
    );
  }

  /// Multimodal Vision OCR + Translation (used for Thai & Myanmar images).
  Future<OcrTranslateResult> translateImage({
    required String imageBase64,
    required String from,
    required String to,
    String mimeType = 'image/jpeg',
  }) async {
    _requireCloud();
    final uri = Uri.parse('${AppConfig.workerBaseUrl}/v1/ocr-translate');
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'X-App-Token': AppConfig.appApiToken,
            },
            body: jsonEncode({
              'imageBase64': imageBase64,
              'mimeType': mimeType,
              'from': from,
              'to': to,
            }),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const TranslateException(
        'အင်တာနက်ချိတ်ဆက်မှု မရပါ — ကွန်ရက်ပြန်စစ်ပါ။',
      );
    }

    if (response.statusCode == 400 || response.statusCode == 413) {
      throw const TranslateException(
        'စာသား ရှည်လွန်းပါသည် — အများဆုံး စာလုံး ၂၀၀၀ အထိသာ ဘာသာပြန်နိုင်ပါသည်။',
      );
    }
    if (response.statusCode == 429) {
      throw const TranslateException(
        'တစ်မိနစ်အတွင်း အကြိမ်ရေ များနေပါသည် — ခဏစောင့်ပြီး ပြန်စမ်းပါ။',
      );
    }
    if (response.statusCode != 200) {
      throw TranslateException('ဓာတ်ပုံ ဘာသာပြန်မရပါ (HTTP ${response.statusCode})');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    final extracted = (map['extracted'] as String? ?? '').trim();
    var translated = (map['translated'] as String? ?? '').trim();
    if (to == 'my' && translated.isNotEmpty) {
      translated = BurmeseText.warmBurmese(
        BurmeseText.normalizeMyanmar(translated),
      );
    }
    final detectedLang = (map['detectedLang'] as String?)?.trim();
    return OcrTranslateResult(
      extracted: extracted,
      translated: translated,
      detectedLang: (detectedLang != null && detectedLang.isNotEmpty)
          ? detectedLang
          : null,
    );
  }

  /// AI Understand Mode: explains what a message/document means, actions, deadline, warnings.
  Future<UnderstandResult> understandText({
    required String text,
    String context = 'daily',
  }) async {
    _requireCloud();
    final uri = Uri.parse('${AppConfig.workerBaseUrl}/v1/understand');
    final http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'X-App-Token': AppConfig.appApiToken,
            },
            body: jsonEncode({
              'text': text.trim(),
              'context': context,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const TranslateException(
        'အင်တာနက်ချိတ်ဆက်မှု မရပါ — ကွန်ရက်ပြန်စစ်ပါ။',
      );
    }

    if (response.statusCode != 200) {
      throw TranslateException('ရှင်းပြချက် မရပါ (HTTP ${response.statusCode})');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    return UnderstandResult(
      summary: (map['summary'] as String? ?? '').trim(),
      actions: (map['actions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      deadline: (map['deadline'] as String? ?? '').trim(),
      warnings: (map['warnings'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      disclaimer: (map['disclaimer'] as String? ?? '').trim(),
    );
  }
}
