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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        const Text(
          'ဆက်တင်များ',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 14),

        // Auto-speak foreign toggle
        Card(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            activeThumbColor: SakarColors.jadeGlow,
            title: const Text(
              'EN/TH/JP/CN အလိုအလျောက် အသံထွက်',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'မြန်မာလိုပြောပြီးတာနဲ့ နိုင်ငံခြားဘာသာ အသံချက်ချင်းဖွင့်ပေးမည်',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ),
            value: state.autoSpeakForeign,
            onChanged: ctrl.setAutoSpeak,
          ),
        ),
        const SizedBox(height: 12),

        // Spoken vs Formal Burmese toggle
        Card(
          child: SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            activeThumbColor: SakarColors.jadeGlow,
            title: const Text(
              'စကားပြောပုံစံ မြန်မာစာ (ပါတယ်)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'နေ့စဉ်စကားပြောပုံစံ ပိုမိုသဘာဝကျစေရန် (ပိတ်ထားပါက စာရေးပုံစံ ပါသည်)',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ),
            value: state.spokenBurmese,
            onChanged: ctrl.setSpokenBurmese,
          ),
        ),
        const SizedBox(height: 12),

        // TTS Speed — stacked cleanly so Burmese text never squishes
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.speed_rounded,
                      color: SakarColors.jadeGlow,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'အသံထွက် အမြန်နှုန်း (TTS)',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: SakarColors.sakarJade.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${state.ttsSpeed.toStringAsFixed(2)}x',
                        style: const TextStyle(
                          color: SakarColors.jadeGlow,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: 0.75, label: Text('0.75x ဖြည်း')),
                    ButtonSegment(value: 1.0, label: Text('1.0x ပုံမှန်')),
                    ButtonSegment(value: 1.15, label: Text('1.15x မြန်')),
                  ],
                  selected: {state.ttsSpeed},
                  onSelectionChanged: (set) => ctrl.setTtsSpeed(set.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Rewarded Ad-Free Card — clean stacked layout
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.workspace_premium_rounded,
                      color: SakarColors.warmAmber,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        state.adFreeActive
                            ? 'ကြော်ငြာမပါ Mode ဖွင့်ထားပါသည်'
                            : 'မိနစ် ၃၀ ကြော်ငြာပိတ်ရန်',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'ဗီဒီယိုကြော်ငြာတစ်ခုကြည့်ပြီး မိနစ် ၃၀ အေးဆေးသုံးနိုင်ပါသည်',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: SakarColors.warmAmber,
                    foregroundColor: SakarColors.obsidianCanvas,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  onPressed: state.adFreeActive
                      ? null
                      : () async {
                          final shown = await ctrl.activateRewardedAdFree();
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
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 20),
                  label: Text(state.adFreeActive ? 'ဖွင့်ထားပြီး' : 'ကြော်ငြာကြည့်ပြီး ဖွင့်မည်'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Local Cache Management
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: const Icon(
              Icons.cleaning_services_outlined,
              color: SakarColors.jadeTint,
            ),
            title: const Text(
              'ဘာသာပြန် Cache ရှင်းလင်းရန်',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            subtitle: const Text(
              'ဖုန်းထဲသိမ်းထားသော ဘာသာပြန် cache များကို ဖျက်မည်',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            trailing: TextButton(
              onPressed: () async {
                await ref.read(localDbProvider).clearCache();
                ref.read(translateApiProvider).clearMemoryCache();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Cache ရှင်းလင်းပြီးပါပြီ')),
                  );
                }
              },
              child: const Text('ရှင်းမည်'),
            ),
          ),
        ),
      ],
    );
  }
}
