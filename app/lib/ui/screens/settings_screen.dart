import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(translatorControllerProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, SakarColors.dockClearance),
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

          // Section 1: Voice & Translation (Tonal #102026 card, no thick border)
          const _SectionLabel('အသံနှင့် ဘာသာပြန်'),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: SakarColors.foreignCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SakarColors.subtleBorder, width: 0.5),
            ),
            child: Column(
              children: [
                _ToggleRow(
                  title: 'အလိုအလျောက် အသံထွက်',
                  subtitle: 'EN / TH / JP / CN ဘာသာပြန်ပြီးတာနဲ့ အလိုလို အသံဖွင့်',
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
          ),
          const SizedBox(height: 18),

          // Section 2: General & Storage
          const _SectionLabel('အထွေထွေ'),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: SakarColors.foreignCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SakarColors.subtleBorder, width: 0.5),
            ),
            child: Column(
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
                      GestureDetector(
                        onTap: state.adFreeActive
                            ? null
                            : () async {
                                final shown =
                                    await ctrl.activateRewardedAdFree();
                                if (!shown && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'ကြော်ငြာ အဆင်သင့်မဖြစ်သေးပါ — ခဏနေမှ ပြန်နှိပ်ပါ။',
                                      ),
                                    ),
                                  );
                                }
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: state.adFreeActive
                                ? SakarColors.slateElevated
                                : SakarColors.sakarJade.withValues(alpha: 0.32),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            state.adFreeActive ? 'ဖွင့်ပြီး' : 'ဖွင့်မည်',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: state.adFreeActive
                                  ? SakarColors.textMuted
                                  : SakarColors.jadeGlow,
                            ),
                          ),
                        ),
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
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cache ရှင်းလင်းပြီးပါပြီ'),
                          ),
                        );
                      }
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
              ],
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
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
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
          Transform.scale(
            scale: 0.82,
            child: Switch(
              value: value,
              activeThumbColor: SakarColors.jadeGlow,
              onChanged: onChanged,
            ),
          ),
        ],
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
          duration: const Duration(milliseconds: 150),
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
              color:
                  selected ? SakarColors.jadeGlow : SakarColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
