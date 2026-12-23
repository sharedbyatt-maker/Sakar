import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';
import '../widgets/understand_sheet.dart';
import 'fullscreen_card.dart';

enum _TypeDirection { myToForeign, foreignToMy, autoToMy }

class LiveScreen extends ConsumerStatefulWidget {
  const LiveScreen({super.key});

  @override
  ConsumerState<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends ConsumerState<LiveScreen> {
  final TextEditingController _writeController = TextEditingController();
  _TypeDirection _typeDirection = _TypeDirection.myToForeign;
  bool _chatView = false;

  @override
  void dispose() {
    _writeController.dispose();
    super.dispose();
  }

  void _cycleDirection() {
    setState(() {
      switch (_typeDirection) {
        case _TypeDirection.myToForeign:
          _typeDirection = _TypeDirection.foreignToMy;
        case _TypeDirection.foreignToMy:
          _typeDirection = _TypeDirection.autoToMy;
        case _TypeDirection.autoToMy:
          _typeDirection = _TypeDirection.myToForeign;
      }
    });
  }

  void _submitTyped() {
    final text = _writeController.text.trim();
    if (text.isEmpty) return;
    _writeController.clear();
    FocusScope.of(context).unfocus();
    final ctrl = ref.read(translatorControllerProvider.notifier);
    switch (_typeDirection) {
      case _TypeDirection.myToForeign:
        ctrl.translateText(text: text, fromMyanmar: true);
      case _TypeDirection.foreignToMy:
        ctrl.translateText(text: text, fromMyanmar: false);
      case _TypeDirection.autoToMy:
        ctrl.translateText(text: text, fromMyanmar: false, autoDetect: true);
    }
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

    final dirLabel = switch (_typeDirection) {
      _TypeDirection.myToForeign => 'MY→${state.foreignLang.shortCode}',
      _TypeDirection.foreignToMy => '${state.foreignLang.shortCode}→MY',
      _TypeDirection.autoToMy => 'AUTO→MY',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        children: [
          // Top compact language bar + Chat/Split toggle + 180-degree Flip button
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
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
                            padding: const EdgeInsets.symmetric(vertical: 7),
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
                                fontSize: 12,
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
              const SizedBox(width: 6),
              _TopIconButton(
                tooltip: _chatView ? 'Split မြင်ကွင်း' : 'Chat မှတ်တမ်းမြင်ကွင်း',
                active: _chatView,
                icon: _chatView ? Icons.view_agenda_outlined : Icons.forum_outlined,
                onPressed: () => setState(() => _chatView = !_chatView),
              ),
              const SizedBox(width: 6),
              _TopIconButton(
                tooltip: 'အပေါ်ခြမ်း 180° လှည့်ရန်',
                active: state.flipTopPanel,
                icon: Icons.screen_rotation,
                onPressed: ctrl.toggleFlipTop,
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Context Mode Strip (Daily / Medical / Work) + Tone & Gender Guard
          Row(
            children: [
              ...TranslateContext.values.map((ctx) {
                final selected = state.contextMode == ctx;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: GestureDetector(
                      onTap: () => ctrl.setContextMode(ctx),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: selected
                              ? SakarColors.sakarJade.withValues(alpha: 0.25)
                              : SakarColors.slateSurface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? SakarColors.jadeGlow
                                : SakarColors.hairlineDark,
                          ),
                        ),
                        child: Text(
                          ctx.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? SakarColors.jadeGlow : Colors.white60,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
              // Tone toggle (Polite vs Casual)
              GestureDetector(
                onTap: ctrl.toggleToneMode,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: SakarColors.slateElevated,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: SakarColors.hairlineDark),
                  ),
                  child: Text(
                    state.toneMode == 'polite' ? '🙏 ယဉ်ကျေး' : '😊 ရင်းနှီး',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: SakarColors.amberSubtitle,
                    ),
                  ),
                ),
              ),
              if (state.foreignLang.apiCode == 'th' &&
                  state.toneMode == 'polite') ...[
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: ctrl.toggleSpeakerGender,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                    decoration: BoxDecoration(
                      color: SakarColors.bridgeCobalt.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: SakarColors.cobaltGlow),
                    ),
                    child: Text(
                      state.speakerGender == 'male' ? 'ครับ' : 'ค่ะ',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: SakarColors.cobaltGlow,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          // MAIN CONTENT: Chat Transcript View OR Split-Screen Dual Panel
          if (_chatView)
            Expanded(
              child: _buildChatTranscript(context, state, ctrl),
            )
          else ...[
            // TOP HALF: Foreign Language (Bridge Cobalt Accent + Pronunciation Guide)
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
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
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
                            tooltip: 'AI ရှင်းပြချက် (Understand)',
                            icon: const Icon(
                              Icons.lightbulb_outline_rounded,
                              size: 19,
                              color: SakarColors.warmAmber,
                            ),
                            onPressed: state.foreignText.isEmpty
                                ? null
                                : () => showUnderstandSheet(
                                      context,
                                      ref,
                                      text: state.foreignText,
                                      contextMode: state.contextMode.apiValue,
                                    ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: '0.75x ဖြည်းဖြည်းဖတ်ရန်',
                            icon: const Icon(Icons.slow_motion_video, size: 19),
                            onPressed: () =>
                                ctrl.speakForeign(overrideSpeed: 0.75),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'အသံပြန်ဖွင့်ရန်',
                            icon: const Icon(Icons.volume_up, size: 20),
                            onPressed: () => ctrl.speakForeign(),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'မျက်နှာပြင်အပြည့်ပြရန်',
                            icon: const Icon(Icons.fullscreen, size: 20),
                            onPressed: () => _openFullscreen(
                              state.foreignText,
                              state.foreignLang,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 8),
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                state.foreignText.isEmpty
                                    ? '${state.foreignLang.nativeName} စကားပြောရန် (သို့) 🔴 Live နှိပ်ပါ…'
                                    : state.foreignText,
                                style: TextStyle(
                                  fontSize: 21,
                                  height: 1.35,
                                  color: state.foreignText.isEmpty
                                      ? Colors.white38
                                      : Colors.white,
                                ),
                              ),
                              if (state.foreignPronunciation != null &&
                                  state.foreignPronunciation!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: SakarColors.bridgeCobalt
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '🗣️ ${state.foreignPronunciation!}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: SakarColors.cobaltGlow,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ],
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
                padding: EdgeInsets.symmetric(vertical: 4),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  color: SakarColors.jadeGlow,
                  backgroundColor: SakarColors.slateElevated,
                ),
              )
            else
              const SizedBox(height: 6),

            // BOTTOM HALF: Myanmar Subtitle Panel (Sakar Jade + Warm Amber)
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
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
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
                          const SizedBox(width: 6),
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
                          icon: const Icon(Icons.fullscreen, size: 20),
                          onPressed: () => _openFullscreen(
                            state.myanmarText,
                            AppLanguages.myanmar,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Text(
                          state.myanmarText.isEmpty
                              ? 'မြန်မာစာတန်း ဒီမှာ ပေါ်ပါမည်…'
                              : state.myanmarText,
                          style: TextStyle(
                            fontSize: state.burmeseFontSize,
                            height: 1.5,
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
          ],

          if (state.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                state.errorMessage!,
                style: const TextStyle(
                  color: SakarColors.warmAmber,
                  fontSize: 12,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

          const SizedBox(height: 8),

          // Bidirectional + Auto-Detect Paste/Type Bar
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _cycleDirection,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: SakarColors.slateElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SakarColors.hairlineDark),
                  ),
                  child: Text(
                    dirLabel,
                    style: const TextStyle(
                      fontSize: 11,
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
                  onSubmitted: (_) => _submitTyped(),
                  style: const TextStyle(fontSize: 14),
                  decoration: InputDecoration(
                    hintText: _typeDirection == _TypeDirection.myToForeign
                        ? 'မြန်မာလို စာရိုက်/Paste လုပ်ပါ…'
                        : 'စာရိုက်/Paste လုပ်ပါ (Auto/Foreign)…',
                    hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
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
                  padding: const EdgeInsets.all(11),
                  minimumSize: const Size(44, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _submitTyped,
                child: const Icon(Icons.send_rounded, size: 19),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Action Bar: Foreign Mic | 🔴 LIVE PING-PONG | Myanmar Mic
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: state.activeMic == ActiveMic.foreign
                        ? SakarColors.recordingCoral
                        : SakarColors.cobaltActive,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.foreign),
                  icon: Icon(
                    state.activeMic == ActiveMic.foreign
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    size: 18,
                  ),
                  label: Text('${state.foreignLang.shortCode} ပြော'),
                ),
              ),
              const SizedBox(width: 8),
              // Center Ping-Pong Live Interpreter Button
              Expanded(
                flex: 1,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: state.liveModeActive
                        ? SakarColors.recordingCoral
                        : SakarColors.warmAmber,
                    foregroundColor: state.liveModeActive
                        ? Colors.white
                        : SakarColors.obsidianCanvas,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  onPressed: ctrl.toggleLiveMode,
                  icon: Icon(
                    state.liveModeActive
                        ? Icons.stop_circle_outlined
                        : Icons.graphic_eq_rounded,
                    size: 19,
                  ),
                  label: Text(state.liveModeActive ? 'Stop' : 'LIVE'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: state.activeMic == ActiveMic.myanmar
                        ? SakarColors.recordingCoral
                        : SakarColors.sakarJade,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => ctrl.toggleMic(ActiveMic.myanmar),
                  icon: Icon(
                    state.activeMic == ActiveMic.myanmar
                        ? Icons.stop_rounded
                        : Icons.mic_rounded,
                    size: 18,
                  ),
                  label: const Text('မြန်မာ'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildChatTranscript(
    BuildContext context,
    TranslatorState state,
    TranslatorController ctrl,
  ) {
    if (state.liveTranscript.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.forum_outlined, size: 46, color: Colors.white24),
            SizedBox(height: 10),
            Text(
              'LIVE နှိပ်ပြီး အပြန်အလှန် စကားပြောကြည့်ပါ',
              style: TextStyle(color: Colors.white60, fontSize: 14),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (state.isTranslating)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: LinearProgressIndicator(
              minHeight: 3,
              color: SakarColors.jadeGlow,
              backgroundColor: SakarColors.slateElevated,
            ),
          ),
        Expanded(
          child: ListView.separated(
            reverse: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: state.liveTranscript.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final turn = state.liveTranscript[state.liveTranscript.length - 1 - idx];
              final alignRight = turn.isFromMyanmar;
              return Align(
                alignment:
                    alignRight ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.84,
                  ),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: alignRight
                        ? SakarColors.sakarJade.withValues(alpha: 0.25)
                        : SakarColors.bridgeCobalt.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: alignRight
                          ? SakarColors.jadeGlow.withValues(alpha: 0.5)
                          : SakarColors.cobaltGlow.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        turn.sourceText,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        turn.translatedText,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: alignRight
                              ? Colors.white
                              : SakarColors.amberSubtitle,
                        ),
                      ),
                      if (turn.pronunciation != null &&
                          turn.pronunciation!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '🗣️ ${turn.pronunciation!}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: SakarColors.cobaltGlow,
                          ),
                        ),
                      ],
                      if (alignRight) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: InkWell(
                            onTap: () => ctrl.speakPhrase(
                              turn.translatedText,
                              turn.foreignLang,
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.volume_up_rounded,
                                size: 18,
                                color: SakarColors.jadeGlow,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TopIconButton extends StatelessWidget {
  final String tooltip;
  final bool active;
  final IconData icon;
  final VoidCallback onPressed;

  const _TopIconButton({
    required this.tooltip,
    required this.active,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: active
            ? SakarColors.sakarJade.withValues(alpha: 0.25)
            : SakarColors.slateSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? SakarColors.jadeGlow : SakarColors.hairlineDark,
        ),
      ),
      child: IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tooltip,
        icon: Icon(
          icon,
          size: 19,
          color: active ? SakarColors.jadeGlow : Colors.white70,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
