import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sakar_theme.dart';
import '../../services/offline_ai_service.dart';
import '../../state/translator_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  OfflineAiStatus _offline = const OfflineAiStatus();
  StreamSubscription<Map<String, dynamic>>? _sub;
  String? _downloadingVoiceId;
  int _voicePercent = 0;
  bool _downloadingTranslator = false;
  int _translatorPercent = 0;
  String _translatorStage = '';
  final Set<String> _busyMlKit = {};

  @override
  void initState() {
    super.initState();
    _refreshStatus();
    _sub = ref.read(offlineAiServiceProvider).events.listen(_handleEvent);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    final status =
        await ref.read(translatorControllerProvider.notifier).refreshOfflineStatus();
    if (mounted) {
      setState(() => _offline = status);
    }
  }

  void _handleEvent(Map<String, dynamic> ev) {
    if (!mounted) return;
    final type = ev['type'];
    if (type == 'voiceProgress') {
      final id = ev['id']?.toString();
      final pct = (ev['percent'] as num?)?.toInt() ?? 0;
      final done = ev['done'] == true;
      final err = ev['error'] as String?;
      setState(() {
        if (done) {
          _downloadingVoiceId = null;
          _voicePercent = 0;
        } else {
          _downloadingVoiceId = id;
          _voicePercent = pct;
        }
      });
      if (done) {
        _refreshStatus();
        if (err != null && err != 'Cancelled') {
          _snack('အသံဒေါင်းလုဒ် မအောင်မြင်ပါ: $err');
        } else if (err == null) {
          _snack('Offline မြန်မာအသံ သွင်းပြီးပါပြီ ✓');
        }
      }
    } else if (type == 'translatorProgress') {
      final pct = (ev['percent'] as num?)?.toInt() ?? 0;
      final stage = ev['stage']?.toString() ?? '';
      final done = ev['done'] == true;
      final err = ev['error'] as String?;
      setState(() {
        if (done) {
          _downloadingTranslator = false;
          _translatorPercent = 0;
          _translatorStage = '';
        } else {
          _downloadingTranslator = true;
          _translatorPercent = pct;
          _translatorStage = stage;
        }
      });
      if (done) {
        _refreshStatus();
        if (err != null && err != 'Cancelled') {
          _snack('Offline ဘာသာပြန် Pack မအောင်မြင်ပါ: $err');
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

  void _showLicensesSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakarColors.burmeseCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Open-Source Licenses & Credits',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: SakarColors.textPrimary,
                  ),
                ),
                SizedBox(height: 12),
                _LicenseLine(
                  title: 'MBoard Integration Architecture',
                  detail: 'MIT License · github.com/eimg/mboard',
                ),
                _LicenseLine(
                  title: 'Nara Mini v1 (Offline Burmese TTS)',
                  detail: 'Apache License 2.0 · YeeNyunn/nara-mini-v1',
                ),
                _LicenseLine(
                  title: 'Freococo Myanmar ASR & Translator 210M Pro',
                  detail: 'Apache License 2.0 · huggingface.co/freococo',
                ),
                _LicenseLine(
                  title: 'Silero VAD & ONNX Runtime',
                  detail: 'MIT License · Microsoft / Silero',
                ),
                _LicenseLine(
                  title: 'SentencePiece & CMUdict',
                  detail: 'Apache 2.0 / BSD Notice · Google / CMU',
                ),
                _LicenseLine(
                  title: 'Plus Jakarta Sans & Noto Sans Myanmar',
                  detail: 'SIL Open Font License 1.1 · Google Fonts',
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

    final stageLabel = switch (_translatorStage) {
      'expanding' => 'ဖြည်နေသည်…',
      'verifying' => 'စစ်ဆေးနေသည်…',
      _ => 'ဒေါင်းလုဒ်ဆွဲနေသည်…',
    };

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          16,
          12,
          16,
          SakarColors.dockClearance,
        ),
        children: [
          const Text(
            'ဆက်တင်များ',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: SakarColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),

          // Section 1: Voice & Translation
          const _SectionLabel('အသံနှင့် ဘာသာပြန်'),
          const SizedBox(height: 6),
          _CardGroup(
            children: [
              _ToggleRow(
                title: 'အလိုအလျောက် အသံထွက်',
                subtitle: 'ဘာသာပြန်ပြီးတာနဲ့ အလိုလို အသံဖွင့်ပေးမည်',
                value: state.autoSpeakForeign,
                onChanged: ctrl.setAutoSpeak,
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              _ToggleRow(
                title: 'စကားပြောပုံစံ မြန်မာစာ',
                subtitle: 'ပါတယ် (ဖွင့်) · ပါသည် (ပိတ်)',
                value: state.spokenBurmese,
                onChanged: ctrl.setSpokenBurmese,
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'အသံထွက် အမြန်နှုန်း',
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
                            onTap: () => ctrl.setTtsSpeed(0.75),
                          ),
                          _SpeedPill(
                            label: '1.0x',
                            selected: state.ttsSpeed == 1.0,
                            onTap: () => ctrl.setTtsSpeed(1.0),
                          ),
                          _SpeedPill(
                            label: '1.15x',
                            selected: state.ttsSpeed == 1.15,
                            onTap: () => ctrl.setTtsSpeed(1.15),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Section 2: Offline AI Engines (Android only)
          if (ai.isSupported) ...[
            const SizedBox(height: 18),
            const _SectionLabel('Offline AI အင်ဂျင်များ (အင်တာနက်မလို)'),
            const SizedBox(height: 6),

            // 2a. Offline Burmese Mic (Freococo ASR)
            _CardGroup(
              children: [
                _ToggleRow(
                  title: 'Offline မြန်မာ Mic (Freococo)',
                  subtitle: _offline.asrAvailable
                      ? 'အဆင်သင့် · Google Services မလိုဘဲ စကားဖမ်း'
                      : 'အသုံးမပြုနိုင်သေးပါ',
                  value: state.preferOfflineBurmeseMic && _offline.asrAvailable,
                  onChanged: _offline.asrAvailable
                      ? ctrl.setPreferOfflineBurmeseMic
                      : (_) {},
                ),
              ],
            ),
            const SizedBox(height: 10),

            // 2b. Offline Burmese Voices (Nara Mini v1)
            _CardGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Offline မြန်မာအသံထွက် (Nara Mini)',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: SakarColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        _offline.hasInstalledVoice ? 'အဆင်သင့်' : '~56 MB',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _offline.hasInstalledVoice
                              ? SakarColors.jadeGlow
                              : SakarColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_offline.voices.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
                    child: Text(
                      'အသံစာရင်း ရယူနေပါသည်…',
                      style: TextStyle(
                        fontSize: 12,
                        color: SakarColors.textSecondary,
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < _offline.voices.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, indent: 16, endIndent: 16),
                    _VoiceRow(
                      voice: _offline.voices[i],
                      isDownloading:
                          _downloadingVoiceId == _offline.voices[i].id,
                      progressPercent: _voicePercent,
                      anyDownloading: _downloadingVoiceId != null,
                      onDownload: () =>
                          ai.downloadVoice(_offline.voices[i].id),
                      onCancel: () => ai.cancelVoiceDownload(),
                      onSelect: () async {
                        await ai.selectVoice(_offline.voices[i].id);
                        await _refreshStatus();
                      },
                      onDelete: () async {
                        await ai.deleteVoice(_offline.voices[i].id);
                        await _refreshStatus();
                      },
                    ),
                  ],
              ],
            ),
            const SizedBox(height: 10),

            // 2c. Offline 5-Language Translator Pack
            _CardGroup(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Offline ဘာသာပြန် Pack',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: SakarColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _offline.translatorReady
                                      ? 'MY ⇄ EN အဆင်သင့် (အင်တာနက်မလို)'
                                      : 'MY ⇄ EN (~${_offline.translatorSizeMb > 0 ? _offline.translatorSizeMb.round() : 254} MB)',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: SakarColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_downloadingTranslator)
                            TextButton(
                              onPressed: ai.cancelTranslatorDownload,
                              child: const Text(
                                'ပယ်ဖျက်',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: SakarColors.recordingCoral,
                                ),
                              ),
                            )
                          else if (_offline.translatorReady)
                            IconButton(
                              tooltip: 'ဖျက်ရန်',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: SakarColors.textSecondary,
                              ),
                              onPressed: () async {
                                await ai.deleteTranslator();
                                if (state.offlineModeOnly) {
                                  await ctrl.setOfflineModeOnly(false);
                                }
                                await _refreshStatus();
                              },
                            )
                          else
                            _TonalPillButton(
                              label: 'ဒေါင်းလုဒ်',
                              onTap: () => ai.downloadTranslator(),
                            ),
                        ],
                      ),
                      if (_downloadingTranslator) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: _translatorPercent > 0
                              ? _translatorPercent / 100.0
                              : null,
                          color: SakarColors.jadeGlow,
                          backgroundColor: SakarColors.obsidianCanvas,
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$stageLabel $_translatorPercent%',
                          style: const TextStyle(
                            fontSize: 11,
                            color: SakarColors.jadeGlow,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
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
                              installed: _offline.mlKitPacks.contains(item.$1),
                              busy: _busyMlKit.contains(item.$1),
                              onTap: () async {
                                final code = item.$1;
                                final installed =
                                    _offline.mlKitPacks.contains(code);
                                setState(() => _busyMlKit.add(code));
                                if (installed) {
                                  await ai.deleteMlKitPack(code);
                                } else {
                                  final err =
                                      await ai.downloadMlKitPack(code);
                                  if (err != null) {
                                    _snack('${item.$2} pack မရပါ: $err');
                                  }
                                }
                                if (mounted) {
                                  setState(() => _busyMlKit.remove(code));
                                }
                                await _refreshStatus();
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_offline.translatorReady) ...[
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  _ToggleRow(
                    title: 'အင်တာနက်မလို Mode',
                    subtitle: 'ဖွင့်ထားပါက ဖုန်းထဲက AI ကိုပဲ တိုက်ရိုက်သုံးမည်',
                    value: state.offlineModeOnly,
                    onChanged: ctrl.setOfflineModeOnly,
                  ),
                ],
              ],
            ),
          ],

          const SizedBox(height: 18),

          // Section 3: General & Storage
          const _SectionLabel('အထွေထွေ'),
          const SizedBox(height: 6),
          _CardGroup(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.adFreeActive
                                ? 'ကြော်ငြာမပါ Mode ဖွင့်ထားသည်'
                                : 'မိနစ် ၃၀ ကြော်ငြာပိတ်ရန်',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: SakarColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'ဗီဒီယို ၁ ခုကြည့်ပြီး မိနစ် ၃၀ ကြော်ငြာပိတ်ပါ',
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
                      label: state.adFreeActive ? 'ဖွင့်ပြီး' : 'ဖွင့်မည်',
                      disabled: state.adFreeActive,
                      onTap: () async {
                        final shown = await ctrl.activateRewardedAdFree();
                        if (!shown && context.mounted) {
                          _snack(
                            'ကြော်ငြာ အဆင်သင့်မဖြစ်သေးပါ — ခဏနေမှ ပြန်နှိပ်ပါ။',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                title: const Text(
                  'ဘာသာပြန် Cache ရှင်းလင်းရန်',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.textPrimary,
                  ),
                ),
                subtitle: const Text(
                  'ဖုန်းထဲသိမ်းထားသော cache များကို ဖျက်မည်',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: SakarColors.textSecondary,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    await ref.read(localDbProvider).clearCache();
                    ref.read(translateApiProvider).clearMemoryCache();
                    _snack('Cache ရှင်းလင်းပြီးပါပြီ');
                  },
                  child: const Text(
                    'ရှင်းမည်',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                title: const Text(
                  'Open-Source Licenses & Credits',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.textPrimary,
                  ),
                ),
                subtitle: const Text(
                  'Nara Mini · Freococo · MBoard · Silero · ONNX',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: SakarColors.textSecondary,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                  color: SakarColors.textMuted,
                ),
                onTap: _showLicensesSheet,
              ),
            ],
          ),
        ],
      ),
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
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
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
                        voice.title,
                        style: const TextStyle(
                          fontSize: 13.5,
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
                  tooltip: 'ရွေးချယ်ရန်',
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
                  tooltip: 'ဖျက်ရန်',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: SakarColors.textMuted,
                    size: 19,
                  ),
                  onPressed: onDelete,
                ),
              ] else
                _TonalPillButton(
                  label: 'ဒေါင်းလုဒ်',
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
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

class _ToggleRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      activeTrackColor: SakarColors.jadeGlow.withValues(alpha: 0.45),
      activeThumbColor: SakarColors.jadeGlow,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: SakarColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 11.5,
          color: SakarColors.textSecondary,
        ),
      ),
      value: value,
      onChanged: onChanged,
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
