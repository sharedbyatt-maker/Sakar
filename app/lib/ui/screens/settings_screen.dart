import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'dictionary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sakar_theme.dart';
import '../../services/offline_ai_service.dart';
import '../../state/translator_controller.dart';

class _OfflineUiModel {
  final OfflineAiStatus status;
  final String? downloadingVoiceId;
  final int voicePercent;
  final bool downloadingTranslator;
  final int translatorPercent;
  final String translatorStage;
  final Set<String> busyMlKit;

  const _OfflineUiModel({
    this.status = const OfflineAiStatus(),
    this.downloadingVoiceId,
    this.voicePercent = 0,
    this.downloadingTranslator = false,
    this.translatorPercent = 0,
    this.translatorStage = '',
    this.busyMlKit = const {},
  });

  _OfflineUiModel copyWith({
    OfflineAiStatus? status,
    String? downloadingVoiceId,
    bool clearDownloadingVoice = false,
    int? voicePercent,
    bool? downloadingTranslator,
    int? translatorPercent,
    String? translatorStage,
    Set<String>? busyMlKit,
  }) {
    return _OfflineUiModel(
      status: status ?? this.status,
      downloadingVoiceId: clearDownloadingVoice
          ? null
          : (downloadingVoiceId ?? this.downloadingVoiceId),
      voicePercent: voicePercent ?? this.voicePercent,
      downloadingTranslator:
          downloadingTranslator ?? this.downloadingTranslator,
      translatorPercent: translatorPercent ?? this.translatorPercent,
      translatorStage: translatorStage ?? this.translatorStage,
      busyMlKit: busyMlKit ?? this.busyMlKit,
    );
  }
}

String _burmeseVoiceName(OfflineVoiceInfo v) {
  return switch (v.id) {
    'htet-myat' => 'ထက်မြတ်',
    'shoon' => 'ရွှန်း',
    'thazin' => 'သဇင်',
    'ko-banyar' => 'ကိုဗညား',
    _ => v.title,
  };
}

String _translatorStageLabel(String stage) {
  return switch (stage) {
    'expanding' => 'ပြင်ဆင်နေတယ်…',
    'verifying' => 'စစ်ဆေးနေတယ်…',
    _ => 'ဒေါင်းနေတယ်…',
  };
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final ValueNotifier<_OfflineUiModel> _ui =
      ValueNotifier(const _OfflineUiModel());
  StreamSubscription<Map<String, dynamic>>? _sub;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _sub = ref.read(offlineAiServiceProvider).events.listen(_handleEvent);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ui.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final status = await ref
        .read(translatorControllerProvider.notifier)
        .refreshOfflineStatus();
    if (!mounted) return;
    _ui.value = _ui.value.copyWith(status: status);
  }

  void _handleEvent(Map<String, dynamic> ev) {
    if (!mounted) return;
    final type = ev['type'];
    if (type == 'voiceProgress') {
      final id = ev['id']?.toString();
      final pct = (ev['percent'] as num?)?.toInt() ?? 0;
      final done = ev['done'] == true;
      final err = ev['error'] as String?;
      _ui.value = done
          ? _ui.value.copyWith(clearDownloadingVoice: true, voicePercent: 0)
          : _ui.value.copyWith(downloadingVoiceId: id, voicePercent: pct);
      if (done) {
        _refreshStatus();
        if (err != null && err != 'Cancelled') {
          _snack('အသံဒေါင်းလုဒ် မအောင်မြင်ပါ — ပြန်စမ်းကြည့်ပါ');
        } else if (err == null) {
          _snack('မြန်မာအသံ သွင်းပြီးပါပြီ ✓');
        }
      }
    } else if (type == 'translatorProgress') {
      final pct = (ev['percent'] as num?)?.toInt() ?? 0;
      final stage = ev['stage']?.toString() ?? '';
      final done = ev['done'] == true;
      final err = ev['error'] as String?;
      _ui.value = done
          ? _ui.value.copyWith(
              downloadingTranslator: false,
              translatorPercent: 0,
              translatorStage: '',
            )
          : _ui.value.copyWith(
              downloadingTranslator: true,
              translatorPercent: pct,
              translatorStage: stage,
            );
      if (done) {
        _refreshStatus();
        if (err != null && err != 'Cancelled') {
          _snack('Offline ဘာသာပြန် Pack မအောင်မြင်ပါ — ပြန်စမ်းကြည့်ပါ');
        } else if (err == null) {
          _snack('Offline ဘာသာပြန် Pack သွင်းပြီးပါပြီ ✓');
        }
      }
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openVoicesSheet() {
    final ai = ref.read(offlineAiServiceProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakarColors.burmeseCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: ValueListenableBuilder<_OfflineUiModel>(
          valueListenable: _ui,
          builder: (context, model, __) {
            final voices = model.status.voices;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SheetHandle(),
                  const SizedBox(height: 14),
                  const Text(
                    'မြန်မာ အသံထွက်',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'အင်တာနက်မလိုဘဲ မြန်မာစာကို အသံထွက်ဖတ်ပြပေးမယ်',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (voices.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'အသံစာရင်း ရယူနေပါတယ်…',
                          style: TextStyle(
                            fontSize: 13,
                            color: SakarColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: SakarColors.foreignCard,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: SakarColors.subtleBorder,
                          width: 0.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < voices.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                indent: 16,
                                endIndent: 16,
                              ),
                            _VoiceRow(
                              voice: voices[i],
                              isDownloading:
                                  model.downloadingVoiceId == voices[i].id,
                              progressPercent: model.voicePercent,
                              anyDownloading: model.downloadingVoiceId != null,
                              onDownload: () {
                                HapticFeedback.lightImpact();
                                ai.downloadVoice(voices[i].id);
                              },
                              onCancel: () {
                                HapticFeedback.selectionClick();
                                ai.cancelVoiceDownload();
                              },
                              onSelect: () async {
                                HapticFeedback.selectionClick();
                                await ai.selectVoice(voices[i].id);
                                await _refreshStatus();
                              },
                              onDelete: () async {
                                HapticFeedback.lightImpact();
                                await ai.deleteVoice(voices[i].id);
                                await _refreshStatus();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openTranslatorSheet() {
    final ai = ref.read(offlineAiServiceProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakarColors.burmeseCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: ValueListenableBuilder<_OfflineUiModel>(
          valueListenable: _ui,
          builder: (context, model, __) {
            final status = model.status;
            final baseMb = status.translatorSizeMb > 0
                ? status.translatorSizeMb.round()
                : 254;
            final stageLabel = _translatorStageLabel(model.translatorStage);

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SheetHandle(),
                  const SizedBox(height: 14),
                  const Text(
                    'Offline ဘာသာပြန်',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'အင်တာနက်မရှိတဲ့နေရာတွေမှာ သုံးဖို့ ကြိုဒေါင်းထားနိုင်တယ်',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    decoration: BoxDecoration(
                      color: SakarColors.foreignCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: SakarColors.subtleBorder,
                        width: 0.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'မြန်မာ ⇄ အင်္ဂလိပ်',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: SakarColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          status.translatorReady
                                              ? 'သွင်းပြီးပါပြီ · အဆင်သင့်'
                                              : 'အခြေခံ Pack · ~$baseMb MB',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: SakarColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (model.downloadingTranslator)
                                    TextButton(
                                      onPressed: () {
                                        HapticFeedback.selectionClick();
                                        ai.cancelTranslatorDownload();
                                      },
                                      child: const Text(
                                        'ပယ်ဖျက်',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: SakarColors.recordingCoral,
                                        ),
                                      ),
                                    )
                                  else if (status.translatorReady)
                                    IconButton(
                                      tooltip: 'ဖျက်မယ်',
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 20,
                                        color: SakarColors.textSecondary,
                                      ),
                                      onPressed: () async {
                                        HapticFeedback.lightImpact();
                                        await ai.deleteTranslator();
                                        final st = ref
                                            .read(translatorControllerProvider);
                                        if (st.offlineModeOnly) {
                                          await ref
                                              .read(
                                                translatorControllerProvider
                                                    .notifier,
                                              )
                                              .setOfflineModeOnly(false);
                                        }
                                        await _refreshStatus();
                                      },
                                    )
                                  else
                                    _TonalPillButton(
                                      label: 'ဒေါင်းမယ်',
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        ai.downloadTranslator();
                                      },
                                    ),
                                ],
                              ),
                              if (model.downloadingTranslator) ...[
                                const SizedBox(height: 10),
                                LinearProgressIndicator(
                                  value: model.translatorPercent > 0
                                      ? model.translatorPercent / 100.0
                                      : null,
                                  color: SakarColors.jadeGlow,
                                  backgroundColor: SakarColors.obsidianCanvas,
                                  minHeight: 4,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '$stageLabel ${model.translatorPercent}%',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: SakarColors.jadeGlow,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              const Text(
                                'ထပ်ဆောင်း ဘာသာစကားများ',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: SakarColors.textMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final item in const [
                                    ('th', 'ထိုင်း (TH)'),
                                    ('ja', 'ဂျပန် (JP)'),
                                    ('zh-Hans', 'တရုတ် (CN)'),
                                  ])
                                    _MlKitPackChip(
                                      label: item.$2,
                                      installed:
                                          status.mlKitPacks.contains(item.$1),
                                      busy: model.busyMlKit.contains(item.$1),
                                      onTap: () async {
                                        HapticFeedback.selectionClick();
                                        final code = item.$1;
                                        final installed =
                                            status.mlKitPacks.contains(code);
                                        final nextBusy =
                                            Set<String>.from(model.busyMlKit)
                                              ..add(code);
                                        _ui.value = _ui.value
                                            .copyWith(busyMlKit: nextBusy);
                                        if (installed) {
                                          await ai.deleteMlKitPack(code);
                                        } else {
                                          final err =
                                              await ai.downloadMlKitPack(code);
                                          if (err != null) {
                                            _snack(
                                              '${item.$2} Pack ဒေါင်းလို့မရပါ',
                                            );
                                          }
                                        }
                                        if (mounted) {
                                          final doneBusy = Set<String>.from(
                                            _ui.value.busyMlKit,
                                          )..remove(code);
                                          _ui.value = _ui.value
                                              .copyWith(busyMlKit: doneBusy);
                                        }
                                        await _refreshStatus();
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (status.translatorReady) ...[
                          const Divider(height: 1, indent: 16, endIndent: 16),
                          Consumer(
                            builder: (context, ref, _) {
                              final offlineOnly = ref.watch(
                                translatorControllerProvider
                                    .select((s) => s.offlineModeOnly),
                              );
                              return SwitchListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 2,
                                ),
                                activeTrackColor: SakarColors.jadeGlow
                                    .withValues(alpha: 0.45),
                                activeThumbColor: SakarColors.jadeGlow,
                                title: const Text(
                                  'အင်တာနက်မလို Mode',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: SakarColors.textPrimary,
                                  ),
                                ),
                                subtitle: const Text(
                                  'အင်တာနက်မသုံးဘဲ ဖုန်းထဲကနေပဲ ဘာသာပြန်',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: SakarColors.textSecondary,
                                  ),
                                ),
                                value: offlineOnly,
                                onChanged: (v) {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(
                                        translatorControllerProvider.notifier,
                                      )
                                      .setOfflineModeOnly(v);
                                },
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAboutSheet() async {
    HapticFeedback.selectionClick();
    final prefs = await SharedPreferences.getInstance();
    final fwErrors = prefs.getInt('diagnostics_framework') ?? 0;
    final asyncErrors = prefs.getInt('diagnostics_async') ?? 0;
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: SakarColors.burmeseCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 14),
                const Text(
                  'Sakar · v1.0.1',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: SakarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Open-Source Licenses & Credits',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: SakarColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                const _LicenseLine(
                  title: 'Privacy Policy',
                  detail: 'https://sakar-api.sharedbyatt.workers.dev/privacy',
                ),
                const _LicenseLine(
                  title: 'MBoard Integration Architecture',
                  detail: 'MIT License · github.com/eimg/mboard',
                ),
                const _LicenseLine(
                  title: 'Nara Mini v1 (Offline Burmese TTS)',
                  detail: 'Apache License 2.0 · YeeNyunn/nara-mini-v1',
                ),
                const _LicenseLine(
                  title: 'Freococo Myanmar ASR & Translator 210M Pro',
                  detail: 'Apache License 2.0 · huggingface.co/freococo',
                ),
                const _LicenseLine(
                  title: 'Silero VAD & ONNX Runtime',
                  detail: 'MIT License · Microsoft / Silero',
                ),
                const _LicenseLine(
                  title: 'SentencePiece & CMUdict',
                  detail: 'Apache 2.0 / BSD Notice · Google / CMU',
                ),
                const _LicenseLine(
                  title: 'Plus Jakarta Sans & Noto Sans Myanmar',
                  detail: 'SIL Open Font License 1.1 · Google Fonts',
                ),
                _LicenseLine(
                  title: 'Local Diagnostics',
                  detail: 'Flutter: $fwErrors · Async: $asyncErrors',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(translatorControllerProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);
    final ai = ref.read(offlineAiServiceProvider);

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: ValueListenableBuilder<_OfflineUiModel>(
        valueListenable: _ui,
        builder: (context, model, __) {
          final status = model.status;
          final selectedVoice = status.voices
              .where((v) => v.installed && v.selected)
              .cast<OfflineVoiceInfo?>()
              .firstOrNull;
          final voiceSubtitle = model.downloadingVoiceId != null
              ? 'ဒေါင်းနေတယ် ${model.voicePercent}%'
              : selectedVoice != null
                  ? '${_burmeseVoiceName(selectedVoice)} · အဆင်သင့်'
                  : 'အသံ ၄ မျိုး ရွေးဒေါင်းနိုင် · 56 MB';

          final packCount = status.mlKitPacks.length;
          final missingLangPack = status.translatorReady &&
              state.foreignLang.apiCode != 'en' &&
              !status.mlKitPacks.contains(state.foreignLang.apiCode);
          final translatorSubtitle = model.downloadingTranslator
              ? '${_translatorStageLabel(model.translatorStage)} ${model.translatorPercent}%'
              : missingLangPack
                  ? '${state.foreignLang.burmeseName} Offline Pack ဒေါင်းရန် လိုပါတယ်'
                  : status.translatorReady
                      ? (state.offlineModeOnly
                              ? 'Offline Mode ဖွင့်ထား'
                              : 'အဆင်သင့်') +
                          (packCount > 0 ? ' · +$packCount ဘာသာ' : '')
                      : 'ဘာသာစကား Pack များ ဒေါင်းရန်';

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              16,
              14,
              16,
              SakarColors.dockClearance,
            ),
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 2),
                child: Text(
                  'ဆက်တင်',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: SakarColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // 1. Voice & Translation
              const _SectionLabel('အသံနှင့် ဘာသာပြန်'),
              const SizedBox(height: 8),
              _CardGroup(
                children: [
                  _IconToggleRow(
                    icon: Icons.volume_up_outlined,
                    title: 'အလိုလို အသံဖွင့်',
                    subtitle: 'ဘာသာပြန်ပြီးတာနဲ့ အသံဖွင့်ပေးမယ်',
                    value: state.autoSpeakForeign,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      ctrl.setAutoSpeak(v);
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  _IconToggleRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: 'စကားပြောပုံစံ မြန်မာစာ',
                    subtitle: 'ပါတယ် (ဖွင့်) · ပါသည် (ပိတ်)',
                    value: state.spokenBurmese,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      ctrl.setSpokenBurmese(v);
                    },
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const _RowIcon(Icons.speed_rounded),
                            const SizedBox(width: 12),
                            const Text(
                              'အသံအမြန်နှုန်း',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: SakarColors.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${state.ttsSpeed.toStringAsFixed(2)}x',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: SakarColors.jadeGlow,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: SakarColors.obsidianCanvas,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              _SpeedPill(
                                label: '0.75x',
                                selected: state.ttsSpeed == 0.75,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.setTtsSpeed(0.75);
                                },
                              ),
                              _SpeedPill(
                                label: '1.0x',
                                selected: state.ttsSpeed == 1.0,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.setTtsSpeed(1.0);
                                },
                              ),
                              _SpeedPill(
                                label: '1.15x',
                                selected: state.ttsSpeed == 1.15,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  ctrl.setTtsSpeed(1.15);
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  _NavRow(
                    icon: Icons.menu_book_outlined,
                    title: 'ကိုယ်ပိုင်အဘိဓာန်',
                    subtitle: 'မြန်မာ ⇄ ${state.foreignLang.burmeseName}',
                    badgeText: 'ဖွင့်မယ်',
                    badgeActive: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DictionaryScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),

              // 2. Offline Usage (Compact 3-row card — zero tech jargon!)
              if (ai.isSupported) ...[
                const SizedBox(height: 20),
                const _SectionLabel('အင်တာနက်မလို သုံးရန်'),
                const SizedBox(height: 8),
                _CardGroup(
                  children: [
                    _IconToggleRow(
                      icon: Icons.mic_none_rounded,
                      title: 'Offline မြန်မာ မိုက်',
                      subtitle: status.asrAvailable
                          ? 'အင်တာနက်မရှိလည်း မြန်မာစကား ဖမ်းနိုင်'
                          : 'လောလောဆယ် မရသေးပါ',
                      value: state.preferOfflineBurmeseMic &&
                          status.asrAvailable,
                      onChanged: status.asrAvailable
                          ? (v) {
                              HapticFeedback.selectionClick();
                              ctrl.setPreferOfflineBurmeseMic(v);
                            }
                          : (_) {},
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    _NavRow(
                      icon: Icons.record_voice_over_outlined,
                      title: 'မြန်မာ အသံထွက်',
                      subtitle: voiceSubtitle,
                      badgeText: model.downloadingVoiceId != null
                          ? '${model.voicePercent}%'
                          : status.hasInstalledVoice
                              ? 'အဆင်သင့်'
                              : 'ရွေးမယ်',
                      badgeActive: status.hasInstalledVoice ||
                          model.downloadingVoiceId != null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _openVoicesSheet();
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    _NavRow(
                      icon: Icons.offline_bolt_outlined,
                      title: 'Offline ဘာသာပြန်',
                      subtitle: translatorSubtitle,
                      badgeText: model.downloadingTranslator
                          ? '${model.translatorPercent}%'
                          : status.translatorReady
                              ? 'အဆင်သင့်'
                              : 'ဒေါင်းရန်',
                      badgeActive: status.translatorReady ||
                          model.downloadingTranslator,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _openTranslatorSheet();
                      },
                    ),
                    const Divider(height: 1, indent: 56, endIndent: 16),
                    _IconToggleRow(
                      icon: Icons.lock_outline_rounded,
                      title: 'သီးသန့် စကားပြောမုဒ်',
                      subtitle: status.translatorReady
                          ? 'ဖုန်းထဲမှာပဲ ဘာသာပြန် · မှတ်တမ်းမသိမ်းပါ'
                          : 'Offline ဘာသာပြန် Pack အရင်ဒေါင်းပါ',
                      value: state.privateMode,
                      onChanged: (status.translatorReady || state.privateMode)
                          ? (v) {
                              HapticFeedback.selectionClick();
                              ctrl.setPrivate(v);
                            }
                          : (_) {},
                    ),
                  ],
                ),
              ],

              // 3. General
              const SizedBox(height: 20),
              const _SectionLabel('အထွေထွေ'),
              const SizedBox(height: 8),
              _CardGroup(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                    child: Row(
                      children: [
                        const _RowIcon(Icons.ondemand_video_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.adFreeActive
                                    ? 'ကြော်ငြာပိတ်ထားပါတယ်'
                                    : 'မိနစ် ၃၀ ကြော်ငြာပိတ်',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: SakarColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'ဗီဒီယို ၁ ခုကြည့်ပြီး မိနစ် ၃၀ ပိတ်မယ်',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: SakarColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _TonalPillButton(
                          label: state.adFreeActive ? 'ဖွင့်ပြီး' : 'ဖွင့်မယ်',
                          disabled: state.adFreeActive,
                          onTap: () async {
                            HapticFeedback.lightImpact();
                            final shown = await ctrl.activateRewardedAdFree();
                            if (!shown && context.mounted) {
                              _snack(
                                'ကြော်ငြာ အဆင်သင့်မဖြစ်သေးပါ — ခဏနေမှ ပြန်နှိပ်ပါ',
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    child: Row(
                      children: [
                        const _RowIcon(Icons.cleaning_services_outlined),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cache ရှင်းမယ်',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: SakarColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'သိမ်းထားတဲ့ Cache တွေ ဖျက်မယ်',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: SakarColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            HapticFeedback.lightImpact();
                            await ref.read(localDbProvider).clearCache();
                            ref.read(translateApiProvider).clearMemoryCache();
                            _snack('Cache ရှင်းပြီးပါပြီ');
                          },
                          child: const Text(
                            'ရှင်းမယ်',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: SakarColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, indent: 56, endIndent: 16),
                  _NavRow(
                    icon: Icons.menu_book_outlined,
                    title: 'ကိုယ်ပိုင်အဘိဓာန်',
                    subtitle: 'မြန်မာ ⇄ ${state.foreignLang.burmeseName}',
                    badgeText: 'ဖွင့်မယ်',
                    badgeActive: false,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DictionaryScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),

              // 4. Discreet Version Footer (tap opens About & Open-Source Licenses)
              const SizedBox(height: 18),
              Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _showAboutSheet,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text(
                      'Sakar · v1.0.1',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.2,
                        color: SakarColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  final IconData icon;
  const _RowIcon(this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: SakarColors.obsidianCanvas.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 16, color: SakarColors.jadeGlow),
    );
  }
}

class _CardGroup extends StatelessWidget {
  final List<Widget> children;
  const _CardGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SakarColors.foreignCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SakarColors.subtleBorder, width: 0.5),
      ),
      child: Column(children: children),
    );
  }
}

class _IconToggleRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _IconToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          _RowIcon(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: SakarColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeTrackColor: SakarColors.jadeGlow.withValues(alpha: 0.45),
            activeThumbColor: SakarColors.jadeGlow,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeText;
  final bool badgeActive;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.badgeActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            _RowIcon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              badgeText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: badgeActive
                    ? SakarColors.jadeGlow
                    : SakarColors.textMuted,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right_rounded,
              size: 19,
              color: SakarColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceRow extends StatelessWidget {
  final OfflineVoiceInfo voice;
  final bool isDownloading;
  final int progressPercent;
  final bool anyDownloading;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  const _VoiceRow({
    required this.voice,
    required this.isDownloading,
    required this.progressPercent,
    required this.anyDownloading,
    required this.onDownload,
    required this.onCancel,
    required this.onSelect,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final gender = voice.female ? 'အမျိုးသမီးအသံ' : 'အမျိုးသားအသံ';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: voice.installed ? onSelect : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _burmeseVoiceName(voice),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: SakarColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '$gender · ${voice.sizeMb.round()} MB',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: SakarColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (isDownloading)
                TextButton(
                  onPressed: onCancel,
                  child: Text(
                    '$progressPercent% · ပယ်ဖျက်',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: SakarColors.recordingCoral,
                    ),
                  ),
                )
              else if (voice.installed) ...[
                IconButton(
                  tooltip: 'ရွေးမယ်',
                  icon: Icon(
                    voice.selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: voice.selected
                        ? SakarColors.jadeGlow
                        : SakarColors.textMuted,
                    size: 21,
                  ),
                  onPressed: onSelect,
                ),
                IconButton(
                  tooltip: 'ဖျက်မယ်',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: SakarColors.textMuted,
                    size: 19,
                  ),
                  onPressed: onDelete,
                ),
              ] else
                _TonalPillButton(
                  label: 'ဒေါင်းမယ်',
                  disabled: anyDownloading,
                  onTap: onDownload,
                ),
            ],
          ),
          if (isDownloading) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: progressPercent > 0 ? progressPercent / 100.0 : null,
              color: SakarColors.jadeGlow,
              backgroundColor: SakarColors.obsidianCanvas,
              minHeight: 3.5,
              borderRadius: BorderRadius.circular(4),
            ),
          ],
        ],
      ),
    );
  }
}

class _MlKitPackChip extends StatelessWidget {
  final String label;
  final bool installed;
  final bool busy;
  final VoidCallback onTap;

  const _MlKitPackChip({
    required this.label,
    required this.installed,
    required this.busy,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: installed
              ? SakarColors.sakarJade.withValues(alpha: 0.25)
              : SakarColors.obsidianCanvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: installed
                ? SakarColors.jadeGlow.withValues(alpha: 0.5)
                : SakarColors.subtleBorder,
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              const SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: SakarColors.jadeGlow,
                ),
              )
            else
              Icon(
                installed
                    ? Icons.check_circle_rounded
                    : Icons.download_rounded,
                size: 13.5,
                color: installed
                    ? SakarColors.jadeGlow
                    : SakarColors.textSecondary,
              ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: installed
                    ? SakarColors.jadeGlow
                    : SakarColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TonalPillButton extends StatelessWidget {
  final String label;
  final bool disabled;
  final VoidCallback onTap;

  const _TonalPillButton({
    required this.label,
    this.disabled = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: disabled
              ? SakarColors.slateElevated
              : SakarColors.sakarJade.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: disabled ? SakarColors.textMuted : SakarColors.jadeGlow,
          ),
        ),
      ),
    );
  }
}

class _LicenseLine extends StatelessWidget {
  final String title;
  final String detail;
  const _LicenseLine({required this.title, required this.detail});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: SakarColors.textPrimary,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            detail,
            style: const TextStyle(
              fontSize: 11.5,
              color: SakarColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: SakarColors.textSecondary,
        ),
      ),
    );
  }
}

class _SpeedPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SpeedPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? SakarColors.sakarJade.withValues(alpha: 0.35)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? SakarColors.jadeGlow
                  : SakarColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
