import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/app_config.dart';
import '../core/burmese_text.dart';
import 'local_db.dart';

class TranslateResult {
  final String text;
  final bool fromCache;

  const TranslateResult({required this.text, required this.fromCache});
}

class TranslateException implements Exception {
  final String message;
  const TranslateException(this.message);

  @override
  String toString() => message;
}

/// Cache-first translation client backed by Cloudflare Workers + Azure Translator F0.
class TranslateApi {
  final LocalDb _db;
  final http.Client _client;

  TranslateApi(this._db, [http.Client? client])
      : _client = client ?? http.Client();

  Future<TranslateResult> translate({
    required String text,
    required String from,
    required String to,
  }) async {
    final cleaned = BurmeseText.collapseRepetitions(
      BurmeseText.normalizeMyanmar(text),
    );
    if (cleaned.isEmpty) {
      return const TranslateResult(text: '', fromCache: true);
    }
    if (from == to) {
      return TranslateResult(text: cleaned, fromCache: true);
    }

    // 1. Local SQLite cache (0 ms, 0 network, $0 quota)
    final localHit = await _db.getCached(from, to, cleaned);
    if (localHit != null && localHit.isNotEmpty) {
      return TranslateResult(text: localHit, fromCache: true);
    }

    // 2. Cloudflare Worker edge proxy -> KV cache -> Azure Translator F0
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
            body: jsonEncode({
              'text': cleaned,
              'from': from,
              'to': to,
            }),
          )
          .timeout(AppConfig.apiTimeout);
    } catch (_) {
      throw const TranslateException(
        'အင်တာနက်ချိတ်ဆက်မှု မရပါ — ကွန်ရက်ပြန်စစ်ပါ။',
      );
    }

    if (response.statusCode == 429) {
      throw const TranslateException(
        'တစ်မိနစ်အတွင်း အကြိမ်ရေ များနေပါသည် — ခဏစောင့်ပြီး ပြန်စမ်းပါ။',
      );
    }
    if (response.statusCode == 503) {
      throw const TranslateException(
        'ယခုလ ဘာသာပြန် quota ပြည့်သွားပါပြီ — ခဏအကြာမှ ပြန်စမ်းပါ။',
      );
    }
    if (response.statusCode != 200) {
      throw TranslateException('ဘာသာပြန်မရပါ (HTTP ${response.statusCode})');
    }

    final map = jsonDecode(response.body) as Map<String, dynamic>;
    var translated = (map['translated'] as String? ?? '').trim();
    if (to == 'my') {
      translated = BurmeseText.warmBurmese(
        BurmeseText.normalizeMyanmar(translated),
      );
    }

    if (translated.isNotEmpty) {
      await _db.putCached(from, to, cleaned, translated);
    }
    return TranslateResult(
      text: translated,
      fromCache: map['cached'] == true,
    );
  }
}
