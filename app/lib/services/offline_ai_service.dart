import 'dart:async';
import '../core/translation_policy.dart';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OfflineValueMismatch implements Exception {
  const OfflineValueMismatch();
}

bool validOfflineRoute(String source, String? pivot, String result) =>
    preservesValues(source, result) && (pivot == null ||
        (preservesValues(source, pivot) && preservesValues(pivot, result)));

class OfflineVoiceInfo {
  final String id;
  final String title;
  final bool female;
  final int bytes;
  final bool installed;
  final bool selected;

  const OfflineVoiceInfo({
    required this.id,
    required this.title,
    required this.female,
    required this.bytes,
    required this.installed,
    required this.selected,
  });

  factory OfflineVoiceInfo.fromMap(Map<dynamic, dynamic> m) => OfflineVoiceInfo(
        id: m['id']?.toString() ?? '',
        title: m['title']?.toString() ?? '',
        female: m['female'] == true,
        bytes: (m['bytes'] as num?)?.toInt() ?? 0,
        installed: m['installed'] == true,
        selected: m['selected'] == true,
      );

  double get sizeMb => bytes / (1024 * 1024);
}

class OfflineAiStatus {
  final bool asrAvailable;
  final List<OfflineVoiceInfo> voices;
  final String? selectedVoice;
  final bool translatorReady;
  final int translatorBytes;
  final List<String> mlKitPacks;

  const OfflineAiStatus({
    this.asrAvailable = false,
    this.voices = const [],
    this.selectedVoice,
    this.translatorReady = false,
    this.translatorBytes = 0,
    this.mlKitPacks = const [],
  });

  bool get hasInstalledVoice => voices.any((v) => v.installed);
  double get translatorSizeMb => translatorBytes / (1024 * 1024);

  factory OfflineAiStatus.fromMap(Map<dynamic, dynamic> m) {
    final rawVoices = (m['voices'] as List<dynamic>?) ?? const [];
    final rawPacks = (m['mlKitPacks'] as List<dynamic>?) ?? const [];
    return OfflineAiStatus(
      asrAvailable: m['asrAvailable'] == true,
      voices: rawVoices
          .whereType<Map<dynamic, dynamic>>()
          .map(OfflineVoiceInfo.fromMap)
          .toList(),
      selectedVoice: m['selectedVoice'] as String?,
      translatorReady: m['translatorReady'] == true,
      translatorBytes: (m['translatorBytes'] as num?)?.toInt() ?? 0,
      mlKitPacks: rawPacks.map((e) => e.toString()).toList(),
    );
  }
}

final offlineAiServiceProvider = Provider<OfflineAiService>(
  (ref) => OfflineAiService(),
);

/// Flutter bridge to Sakar's native Android offline AI engines:
/// 1. Nara Mini v1 Offline Burmese TTS (`voices-v1`, optional ~56 MB download)
/// 2. Freococo Myanmar ASR + Silero VAD Offline Burmese STT (~17 MB bundled)
/// 3. MyanmarTranslator-210M-Pro + ML Kit Offline 5-language Translator
///
/// Safe no-op on iOS and inside `flutter test` where platform channels are absent.
class OfflineAiService {
  static const MethodChannel _method = MethodChannel('sakar/offline_ai');
  static const EventChannel _events = EventChannel('sakar/offline_ai_events');

  int _asrId = 0;
  StreamSubscription<dynamic>? _asrSub;
  Stream<Map<String, dynamic>>? _broadcast;

  bool get isSupported => Platform.isAndroid;

  Stream<Map<String, dynamic>> get events {
    if (!isSupported) return const Stream.empty();
    return _broadcast ??= _events
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .asBroadcastStream();
  }

  Future<OfflineAiStatus> getStatus() async {
    if (!isSupported) return const OfflineAiStatus();
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getStatus');
      if (res == null) return const OfflineAiStatus();
      return OfflineAiStatus.fromMap(res);
    } catch (_) {
      return const OfflineAiStatus();
    }
  }

  Future<bool> downloadVoice(String id) async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('downloadVoice', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelVoiceDownload() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('cancelVoiceDownload');
    } catch (_) {}
  }

  Future<bool> selectVoice(String id) async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('selectVoice', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteVoice(String id) async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('deleteVoice', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> speakBurmese(String text, {double speed = 1.0}) async {
    if (!isSupported) return false;
    try {
      final ok = await _method
          .invokeMethod<bool>(
            'speakBurmese',
            {'text': text, 'speed': speed},
          )
          .timeout(Duration(seconds: (10 + text.runes.length / (4 * speed))
              .ceil().clamp(25, 120).toInt()), onTimeout: () => false);
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopBurmeseSpeech() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('stopBurmeseSpeech');
    } catch (_) {}
  }

  Future<bool> startBurmeseAsr({
    Duration pauseFor = const Duration(milliseconds: 3100),
    void Function()? onSpeech,
    required void Function(String text, bool isFinal) onResult,
    void Function(String message)? onError,
  }) async {
    if (!isSupported) return false;
    final id = ++_asrId;
    await _asrSub?.cancel();
    if (id != _asrId) return false;
    _asrSub = events.listen((ev) {
      if (id != _asrId || ev['id'] != id) return;
      final type = ev['type'];
      if (type == 'asrSpeech') {
        onSpeech?.call();
      } else if (type == 'asrPartial') {
        onResult(ev['text']?.toString() ?? '', false);
      } else if (type == 'asrFinal') {
        _asrSub?.cancel();
        _asrSub = null;
        onResult(ev['text']?.toString() ?? '', true);
      } else if (type == 'asrError') {
        _asrSub?.cancel();
        _asrSub = null;
        onError?.call(ev['message']?.toString() ?? 'Offline ASR error');
        return;
      }
    });
    try {
      final ok = await _method.invokeMethod<bool>('startBurmeseAsr', {'id': id, 'pauseMs': pauseFor.inMilliseconds}) ?? false;
      if (id != _asrId) return false;
      if (!ok) {
        await _asrSub?.cancel();
        _asrSub = null;
      }
      return ok;
    } catch (_) {
      if (id != _asrId) return false;
      await _asrSub?.cancel();
      _asrSub = null;
      return false;
    }
  }

  Future<void> stopBurmeseAsr() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('stopBurmeseAsr');
    } catch (_) {}
  }

  Future<void> cancelBurmeseAsr() async {
    _asrId++;
    await _asrSub?.cancel();
    _asrSub = null;
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('cancelBurmeseAsr');
    } catch (_) {}
  }

  Future<bool> downloadTranslator() async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('downloadTranslator') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelTranslatorDownload() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('cancelTranslatorDownload');
    } catch (_) {}
  }

  Future<bool> deleteTranslator() async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('deleteTranslator') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> downloadMlKitPack(String apiCode) async {
    if (!isSupported) return 'unsupported';
    try {
      return await _method.invokeMethod<String>(
        'downloadMlKitPack',
        {'langCode': apiCode},
      );
    } catch (e) {
      return e.toString();
    }
  }

  Future<bool> deleteMlKitPack(String apiCode) async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>(
            'deleteMlKitPack',
            {'langCode': apiCode},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<String?> translateOffline({
    required String text,
    required String from,
    required String to,
  }) async {
    if (!isSupported) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'translateOffline',
        {'text': text, 'from': from, 'to': to},
      );
      if (res != null && res['ok'] == true) {
        final translated = res['text']?.toString().trim() ?? '';
        if (translated.isEmpty) return null;
        final pivot = res['pivot'] as String?;
        if (!validOfflineRoute(text, pivot, translated)) throw const OfflineValueMismatch();
        return translated;
      }
      return null;
    } on OfflineValueMismatch {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}
