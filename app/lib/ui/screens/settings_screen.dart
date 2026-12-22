import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/translator_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(translatorControllerProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'ဆက်တင်များ',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile(
            title: const Text('EN/TH/JP/CN အလိုအလျောက် အသံထွက်'),
            subtitle: const Text(
              'မြန်မာလိုပြောပြီးတာနဲ့ နိုင်ငံခြားဘာသာ အသံချက်ချင်းဖွင့်ပေးမည်',
            ),
            value: state.autoSpeakForeign,
            onChanged: ctrl.setAutoSpeak,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            title: const Text('အသံထွက် အမြန်နှုန်း (TTS Speed)'),
            subtitle: Text('${state.ttsSpeed.toStringAsFixed(2)}x'),
            trailing: SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 0.75, label: Text('0.75x')),
                ButtonSegment(value: 1.0, label: Text('1.0x')),
                ButtonSegment(value: 1.15, label: Text('1.15x')),
              ],
              selected: {state.ttsSpeed},
              onSelectionChanged: (set) => ctrl.setTtsSpeed(set.first),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.workspace_premium, color: Colors.amber),
            title: Text(
              state.adFreeActive
                  ? 'ကြော်ငြာမပါ Mode ဖွင့်ထားပါသည်'
                  : 'မိနစ် ၃၀ ကြော်ငြာပိတ်ရန် (Rewarded Ad)',
            ),
            subtitle: const Text(
              'ဗီဒီယိုကြော်ငြာတစ်ခုကြည့်ပြီး မိနစ် ၃၀ အေးဆေးသုံးနိုင်ပါသည်',
            ),
            trailing: FilledButton(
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
              child: const Text('ဖွင့်မည်'),
            ),
          ),
        ),
      ],
    );
  }
}
