import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';
import 'fullscreen_card.dart';

class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key});

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  final TextEditingController _writeController = TextEditingController();
  bool _typeFromMyanmar = true;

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
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        children: [
          // Top compact language bar + 180-degree Flip button (fits all 4 languages cleanly)
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: SakarColors.slateSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: SakarColors.hairlineDark),
                  ),
                  child: Row(
                    children: AppLanguages.foreignLanguages.map((lang) {
                      final selected = lang.apiCode == state.foreignLang.apiCode;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => ctrl.setForeignLanguage(lang),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: selected
                                  ? SakarColors.sakarJade
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${lang.flag} ${lang.shortCode}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? Colors.white : Colors.white70,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: state.flipTopPanel
                      ? SakarColors.sakarJade.withValues(alpha: 0.25)
                      : SakarColors.slateSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: state.flipTopPanel
                        ? SakarColors.jadeGlow
                        : SakarColors.hairlineDark,
                  ),
                ),
                child: IconButton(
                  tooltip: 'အပေါ်ခြမ်း 180° လှည့်ရန်',
                  icon: Icon(
                    Icons.screen_rotation,
                    size: 20,
                    color: state.flipTopPanel
                        ? SakarColors.jadeGlow
                        : Colors.white70,
                  ),
                  onPressed: ctrl.toggleFlipTop,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // TOP HALF: Foreign Language (Bridge Cobalt Accent)
          Expanded(
            child: Transform.rotate(
              angle: state.flipTopPanel ? math.pi : 0,
              child: Container(
                decoration: BoxDecoration(
                  color: SakarColors.slateSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: state.activeMic == ActiveMic.foreign
                        ? SakarColors.cobaltGlow
                        : SakarColors.hairlineDark,
                    width: state.activeMic == ActiveMic.foreign ? 1.5 : 1,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: SakarColors.cobaltGlow,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${state.foreignLang.flag} ${state.foreignLang.nativeName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: '0.75x ဖြည်းဖြည်းဖတ်ရန်',
                          icon: const Icon(Icons.slow_motion_video, size: 20),
                          onPressed: () =>
                              ctrl.speakForeign(overrideSpeed: 0.75),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'အသံပြန်ဖွင့်ရန်',
                          icon: const Icon(Icons.volume_up, size: 21),
                          onPressed: () => ctrl.speakForeign(),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'မျက်နှာပြင်အပြည့်ပြရန်',
                          icon: const Icon(Icons.fullscreen, size: 21),
                          onPressed: () => _openFullscreen(
                            state.foreignText,
                            state.foreignLang,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 10),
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

          if (state.isTranslating)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 5),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: SakarColors.jadeGlow,
                backgroundColor: SakarColors.slateElevated,
              ),
            )
          else
            const SizedBox(height: 8),

          // BOTTOM HALF: Myanmar Subtitle Panel (Sakar Jade + Warm Amber Subtitle)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: SakarColors.slateSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: state.activeMic == ActiveMic.myanmar
                      ? SakarColors.jadeGlow
                      : SakarColors.hairlineDark,
                  width: state.activeMic == ActiveMic.myanmar ? 1.5 : 1,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: SakarColors.jadeGlow,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '🇲🇲 မြန်မာ (စာတန်း)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.white70,
                        ),
                      ),
                      if (state.lastWasCached && state.myanmarText.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: SakarColors.cacheMint.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'Cached',
                            style: TextStyle(
                              color: SakarColors.cacheMint,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'စာလုံးသေး',
                        icon: const Icon(Icons.text_decrease, size: 19),
                        onPressed: () => ctrl.adjustBurmeseFontSize(-2),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'စာလုံးကြီး',
                        icon: const Icon(Icons.text_increase, size: 19),
                        onPressed: () => ctrl.adjustBurmeseFontSize(2),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Copy ကူးရန်',
                        icon: const Icon(Icons.copy, size: 18),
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
                        visualDensity: VisualDensity.compact,
                        tooltip: 'မျက်နှာပြင်အပြည့်ပြရန်',
                        icon: const Icon(Icons.fullscreen, size: 21),
                        onPressed: () => _openFullscreen(
                          state.myanmarText,
                          AppLanguages.myanmar,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Text(
                        state.myanmarText.isEmpty
                            ? 'မြန်မာစာတန်း ဒီမှာ ပေါ်ပါမည်…'
                            : state.myanmarText,
                        style: TextStyle(
                          fontSize: state.burmeseFontSize,
                          height: 1.55,
                          fontWeight: FontWeight.w600,
                          color: state.myanmarText.isEmpty
                              ? Colors.white38
                              : SakarColors.amberSubtitle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                state.errorMessage!,
                style: const TextStyle(
                  color: SakarColors.warmAmber,
                  fontSize: 13,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          const SizedBox(height: 10),

          // Bidirectional Write/Paste-to-Translate quick input bar
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () =>
                    setState(() => _typeFromMyanmar = !_typeFromMyanmar),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: SakarColors.slateElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SakarColors.hairlineDark),
                  ),
                  child: Text(
                    _typeFromMyanmar
                        ? 'MY→${state.foreignLang.shortCode}'
                        : '${state.foreignLang.shortCode}→MY',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: SakarColors.jadeGlow,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _writeController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submitTyped(_typeFromMyanmar),
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: _typeFromMyanmar
                        ? 'မြန်မာလို စာရိုက်/Paste လုပ်ပါ…'
                        : '${state.foreignLang.nativeName} စာရိုက်/Paste လုပ်ပါ…',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    filled: true,
                    fillColor: SakarColors.slateElevated,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: SakarColors.hairlineDark),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: SakarColors.jadeGlow),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SakarColors.jadeGlow,
                  foregroundColor: SakarColors.obsidianCanvas,
                  padding: const EdgeInsets.all(12),
                  minimumSize: const Size(46, 46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => _submitTyped(_typeFromMyanmar),
                child: const Icon(Icons.send_rounded, size: 20),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Dual Mic Action Bar — High-Contrast White Text & Icons
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: state.activeMic == ActiveMic.foreign
                        ? SakarColors.recordingCoral
                        : SakarColors.cobaltActive,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.foreign),
                  icon: Icon(
                    state.activeMic == ActiveMic.foreign
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    size: 20,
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
                        ? SakarColors.recordingCoral
                        : SakarColors.sakarJade,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.myanmar),
                  icon: Icon(
                    state.activeMic == ActiveMic.myanmar
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    size: 20,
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
