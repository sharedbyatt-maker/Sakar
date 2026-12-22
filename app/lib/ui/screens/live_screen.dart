import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../state/translator_controller.dart';
import 'fullscreen_card.dart';

class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key});

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  final TextEditingController _writeController = TextEditingController();

  @override
  void dispose() {
    _writeController.dispose();
    super.dispose();
  }

  void _submitTyped(bool fromMyanmar) {
    final text = _writeController.text.trim();
    if (text.isEmpty) return;
    _writeController.clear();
    FocusScope.of(context).unfocus();
    ref
        .read(translatorControllerProvider.notifier)
        .translateText(text: text, fromMyanmar: fromMyanmar);
  }

  void _openFullscreen(String text, AppLanguage lang) {
    if (text.trim().isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullscreenCardScreen(text: text, language: lang),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(translatorControllerProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        children: [
          // Top language selector + 180-degree Flip button
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: AppLanguages.foreignLanguages.map((lang) {
                      final selected = lang.apiCode == state.foreignLang.apiCode;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text('${lang.flag} ${lang.shortCode}'),
                          selected: selected,
                          onSelected: (_) => ctrl.setForeignLanguage(lang),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'အပေါ်ခြမ်း 180° လှည့်ရန်',
                icon: Icon(
                  Icons.screen_rotation,
                  color: state.flipTopPanel
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                onPressed: ctrl.toggleFlipTop,
              ),
            ],
          ),
          const SizedBox(height: 8),

          // TOP HALF: Foreign Language (EN/TH/JP/CN) with TTS controls
          Expanded(
            child: Transform.rotate(
              angle: state.flipTopPanel ? math.pi : 0,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${state.foreignLang.flag} ${state.foreignLang.nativeName}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: '0.75x ဖြည်းဖြည်းဖတ်ရန်',
                            icon: const Icon(Icons.slow_motion_video, size: 20),
                            onPressed: () =>
                                ctrl.speakForeign(overrideSpeed: 0.75),
                          ),
                          IconButton(
                            tooltip: 'အသံပြန်ဖွင့်ရန်',
                            icon: const Icon(Icons.volume_up, size: 22),
                            onPressed: () => ctrl.speakForeign(),
                          ),
                          IconButton(
                            tooltip: 'မျက်နှာပြင်အပြည့်ပြရန်',
                            icon: const Icon(Icons.fullscreen, size: 22),
                            onPressed: () => _openFullscreen(
                              state.foreignText,
                              state.foreignLang,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 12),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Text(
                            state.foreignText.isEmpty
                                ? '${state.foreignLang.nativeName} စကားပြောရန် (သို့) မြန်မာလိုပြောပါ…'
                                : state.foreignText,
                            style: TextStyle(
                              fontSize: 22,
                              height: 1.4,
                              color: state.foreignText.isEmpty
                                  ? Colors.white38
                                  : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          if (state.isTranslating)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: LinearProgressIndicator(minHeight: 3),
            )
          else
            const SizedBox(height: 6),

          // BOTTOM HALF: Myanmar Subtitle Panel (Option A: Big Crisp Text, No OS TTS)
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${AppLanguages.myanmar.flag} မြန်မာ (စာတန်း)',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'စာလုံးသေး',
                          icon: const Icon(Icons.text_decrease, size: 20),
                          onPressed: () => ctrl.adjustBurmeseFontSize(-2),
                        ),
                        IconButton(
                          tooltip: 'စာလုံးကြီး',
                          icon: const Icon(Icons.text_increase, size: 20),
                          onPressed: () => ctrl.adjustBurmeseFontSize(2),
                        ),
                        IconButton(
                          tooltip: 'Copy ကူးရန်',
                          icon: const Icon(Icons.copy, size: 19),
                          onPressed: state.myanmarText.isEmpty
                              ? null
                              : () {
                                  Clipboard.setData(
                                    ClipboardData(text: state.myanmarText),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('မြန်မာစာ Copy ကူးပြီးပါပြီ'),
                                      duration: Duration(seconds: 1),
                                    ),
                                  );
                                },
                        ),
                        IconButton(
                          tooltip: 'မျက်နှာပြင်အပြည့်ပြရန်',
                          icon: const Icon(Icons.fullscreen, size: 22),
                          onPressed: () => _openFullscreen(
                            state.myanmarText,
                            AppLanguages.myanmar,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          state.myanmarText.isEmpty
                              ? 'မြန်မာစာတန်း ဒီမှာ ပေါ်ပါမည်…'
                              : state.myanmarText,
                          style: TextStyle(
                            fontSize: state.burmeseFontSize,
                            height: 1.55,
                            fontWeight: FontWeight.w500,
                            color: state.myanmarText.isEmpty
                                ? Colors.white38
                                : const Color(0xFFFFE082),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.errorMessage!,
                style: const TextStyle(color: Colors.orangeAccent, fontSize: 13),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          const SizedBox(height: 10),

          // Write-to-Talk quick input bar (MY -> Foreign + Auto-Speak)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _writeController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submitTyped(true),
                  decoration: InputDecoration(
                    hintText: 'မြန်မာလို စာရိုက်ပြီး အသံထွက်ပြောခိုင်းပါ…',
                    isDense: true,
                    filled: true,
                    fillColor: const Color(0xFF141E26),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'ပို့ပြီး အသံထွက်ရန်',
                icon: const Icon(Icons.send),
                onPressed: () => _submitTyped(true),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Dual Mic Action Bar (16dp+ away from Banner Ad below)
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: state.activeMic == ActiveMic.foreign
                        ? Colors.redAccent
                        : const Color(0xFF1E3A5F),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.foreign),
                  icon: Icon(
                    state.activeMic == ActiveMic.foreign
                        ? Icons.stop
                        : Icons.mic,
                  ),
                  label: Text(
                    state.activeMic == ActiveMic.foreign
                        ? 'နားထောင်နေသည်…'
                        : '${state.foreignLang.flag} ${state.foreignLang.shortCode} ပြော',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: state.activeMic == ActiveMic.myanmar
                        ? Colors.redAccent
                        : const Color(0xFF0F766E),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.myanmar),
                  icon: Icon(
                    state.activeMic == ActiveMic.myanmar
                        ? Icons.stop
                        : Icons.mic,
                  ),
                  label: Text(
                    state.activeMic == ActiveMic.myanmar
                        ? 'နားထောင်နေသည်…'
                        : '🇲🇲 မြန်မာ ပြော',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
