import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';
import '../widgets/living_voice_orb.dart';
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

  void _openModeSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakarColors.slateSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final st = ref.watch(translatorControllerProvider);
          final ctrl = ref.read(translatorControllerProvider.notifier);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ဘာသာပြန် အခြေအနေနှင့် လေသံ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: SakarColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'အခြေအနေ (Context)',
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: TranslateContext.values.map((c) {
                      final sel = st.contextMode == c;
                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _FilterPill(
                            label: c.label,
                            selected: sel,
                            onTap: () => ctrl.setContextMode(c),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'လေသံ (Tone)',
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _FilterPill(
                        label: 'ယဉ်ကျေး',
                        selected: st.toneMode == 'polite',
                        onTap: () {
                          if (st.toneMode != 'polite') ctrl.toggleToneMode();
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'ရင်းနှီး',
                        selected: st.toneMode == 'casual',
                        onTap: () {
                          if (st.toneMode != 'casual') ctrl.toggleToneMode();
                        },
                      ),
                      if (st.foreignLang.apiCode == 'th' &&
                          st.toneMode == 'polite') ...[
                        const Spacer(),
                        _FilterPill(
                          label: st.speakerGender == 'male'
                              ? 'ကျား (ครับ)'
                              : 'မ (ค่ะ)',
                          selected: true,
                          onTap: ctrl.toggleSpeakerGender,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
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
      _TypeDirection.autoToMy => 'AUTO',
    };

    final orbState = state.isTranslating
        ? VoiceOrbState.translating
        : state.activeMic != ActiveMic.none
            ? VoiceOrbState.listening
            : state.liveModeActive
                ? VoiceOrbState.speaking
                : VoiceOrbState.idle;

    final modeSummary = state.foreignLang.apiCode == 'th' &&
            state.toneMode == 'polite'
        ? '${state.contextMode.label} · ${state.speakerGender == 'male' ? 'ครับ' : 'ค่ะ'}'
        : '${state.contextMode.label} · ${state.toneMode == 'polite' ? 'ယဉ်ကျေး' : 'ရင်းနှီး'}';

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          children: [
            // 1. Clean Top Bar: Language Selector + Mode Pill + Chat/Flip
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: SakarColors.slateSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SakarColors.hairlineDark),
                    ),
                    child: Row(
                      children: AppLanguages.foreignLanguages.map((lang) {
                        final selected =
                            lang.apiCode == state.foreignLang.apiCode;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => ctrl.setForeignLanguage(lang),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: selected
                                    ? SakarColors.slateElevated
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                border: selected
                                    ? Border.all(
                                        color: SakarColors.jadeGlow
                                            .withValues(alpha: 0.45),
                                      )
                                    : null,
                              ),
                              child: Text(
                                lang.shortCode,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  letterSpacing: 0.4,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? SakarColors.jadeGlow
                                      : SakarColors.textSecondary,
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
                  tooltip: modeSummary,
                  active: state.contextMode != TranslateContext.daily ||
                      state.toneMode == 'casual',
                  icon: Icons.tune_rounded,
                  onPressed: _openModeSheet,
                ),
                const SizedBox(width: 6),
                _TopIconButton(
                  tooltip: _chatView ? 'Split မြင်ကွင်း' : 'Chat မှတ်တမ်း',
                  active: _chatView,
                  icon: _chatView
                      ? Icons.view_agenda_outlined
                      : Icons.chat_bubble_outline_rounded,
                  onPressed: () => setState(() => _chatView = !_chatView),
                ),
                const SizedBox(width: 6),
                _TopIconButton(
                  tooltip: '180° လှည့်ရန်',
                  active: state.flipTopPanel,
                  icon: Icons.screen_rotation_outlined,
                  onPressed: ctrl.toggleFlipTop,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 2. Spacious Main Content (takes ~65% of screen height — zero clipping!)
            if (_chatView)
              Expanded(child: _buildChatTranscript(context, state, ctrl))
            else ...[
              // Foreign Language Panel
              Expanded(
                child: Transform.rotate(
                  angle: state.flipTopPanel ? math.pi : 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: SakarColors.slateSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: state.activeMic == ActiveMic.foreign
                            ? SakarColors.jadeGlow
                            : SakarColors.hairlineDark,
                        width: state.activeMic == ActiveMic.foreign ? 1.5 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Text(
                              state.foreignLang.nativeName,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: SakarColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _openModeSheet,
                              child: Text(
                                '· $modeSummary',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: SakarColors.jadeGlow,
                                ),
                              ),
                            ),
                            const Spacer(),
                            _PanelIcon(
                              tooltip: 'AI ရှင်းပြချက်',
                              icon: Icons.auto_awesome_outlined,
                              color: state.foreignText.isEmpty
                                  ? SakarColors.textMuted
                                  : SakarColors.jadeGlow,
                              onPressed: state.foreignText.isEmpty
                                  ? null
                                  : () => showUnderstandSheet(
                                        context,
                                        ref,
                                        text: state.foreignText,
                                        contextMode: state.contextMode.apiValue,
                                      ),
                            ),
                            _PanelIcon(
                              tooltip: '0.75x ဖြည်းဖြည်းဖတ်ရန်',
                              icon: Icons.slow_motion_video_rounded,
                              onPressed: () =>
                                  ctrl.speakForeign(overrideSpeed: 0.75),
                            ),
                            _PanelIcon(
                              tooltip: 'အသံဖွင့်ရန်',
                              icon: Icons.volume_up_outlined,
                              onPressed: () => ctrl.speakForeign(),
                            ),
                            _PanelIcon(
                              tooltip: 'မျက်နှာပြင်အပြည့်',
                              icon: Icons.open_in_full_rounded,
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.foreignText.isEmpty
                                      ? '${state.foreignLang.nativeName} စကားပြောရန် သို့မဟုတ် အောက်မှ Live နှိပ်ပါ'
                                      : state.foreignText,
                                  style: TextStyle(
                                    fontSize: 19,
                                    height: 1.5,
                                    fontWeight: FontWeight.w500,
                                    color: state.foreignText.isEmpty
                                        ? SakarColors.textMuted
                                        : SakarColors.textPrimary,
                                  ),
                                ),
                                if (state.foreignPronunciation != null &&
                                    state.foreignPronunciation!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    state.foreignPronunciation!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color: SakarColors.jadeTint,
                                      fontWeight: FontWeight.w500,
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
                  padding: EdgeInsets.symmetric(vertical: 5),
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: SakarColors.jadeGlow,
                    backgroundColor: SakarColors.slateElevated,
                  ),
                )
              else
                const SizedBox(height: 10),

              // Myanmar Panel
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
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'မြန်မာ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: SakarColors.textSecondary,
                            ),
                          ),
                          if (state.lastWasCached &&
                              state.myanmarText.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: SakarColors.slateElevated,
                                borderRadius: BorderRadius.circular(6),
                                border:
                                    Border.all(color: SakarColors.hairlineDark),
                              ),
                              child: const Text(
                                'Cached',
                                style: TextStyle(
                                  color: SakarColors.textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          _PanelIcon(
                            tooltip: 'စာလုံးသေး',
                            icon: Icons.text_decrease_rounded,
                            onPressed: () => ctrl.adjustBurmeseFontSize(-2),
                          ),
                          _PanelIcon(
                            tooltip: 'စာလုံးကြီး',
                            icon: Icons.text_increase_rounded,
                            onPressed: () => ctrl.adjustBurmeseFontSize(2),
                          ),
                          _PanelIcon(
                            tooltip: 'Copy',
                            icon: Icons.copy_rounded,
                            onPressed: state.myanmarText.isEmpty
                                ? null
                                : () {
                                    Clipboard.setData(
                                      ClipboardData(text: state.myanmarText),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Copy ကူးပြီးပါပြီ'),
                                        duration: Duration(seconds: 1),
                                      ),
                                    );
                                  },
                          ),
                          _PanelIcon(
                            tooltip: 'မျက်နှာပြင်အပြည့်',
                            icon: Icons.open_in_full_rounded,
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
                                ? 'မြန်မာဘာသာပြန် ဒီမှာ ပေါ်ပါမည်'
                                : state.myanmarText,
                            style: TextStyle(
                              fontSize: state.burmeseFontSize,
                              height: 1.6,
                              fontWeight: FontWeight.w500,
                              color: state.myanmarText.isEmpty
                                  ? SakarColors.textMuted
                                  : SakarColors.textPrimary,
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
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  state.errorMessage!,
                  style: const TextStyle(
                    color: SakarColors.recordingCoral,
                    fontSize: 12,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

            const SizedBox(height: 10),

            // 3. Compact Input Bar
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _cycleDirection,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: SakarColors.slateSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: SakarColors.hairlineDark),
                    ),
                    child: Text(
                      dirLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: SakarColors.jadeGlow,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _writeController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submitTyped(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: SakarColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: _typeDirection == _TypeDirection.myToForeign
                          ? 'မြန်မာလို စာရိုက်/Paste လုပ်ပါ'
                          : 'စာရိုက်/Paste လုပ်ပါ',
                      hintStyle: const TextStyle(
                        color: SakarColors.textMuted,
                        fontSize: 13,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      filled: true,
                      fillColor: SakarColors.slateSurface,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: SakarColors.hairlineDark),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: SakarColors.jadeGlow),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: SakarColors.slateElevated,
                    foregroundColor: SakarColors.jadeGlow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: SakarColors.hairlineDark),
                    ),
                  ),
                  onPressed: _submitTyped,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // 4. Unified Voice Control Bar: [Foreign Mic] — (Living Orb) — [Myanmar Mic]
            Row(
              children: [
                Expanded(
                  child: _MicButton(
                    label: state.foreignLang.shortCode,
                    isRecording: state.activeMic == ActiveMic.foreign,
                    onPressed: () => ctrl.toggleMic(ActiveMic.foreign),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: LivingVoiceOrb(
                    orbState: orbState,
                    size: 56,
                    onTap: ctrl.toggleLiveMode,
                  ),
                ),
                Expanded(
                  child: _MicButton(
                    label: 'မြန်မာ',
                    isRecording: state.activeMic == ActiveMic.myanmar,
                    onPressed: () => ctrl.toggleMic(ActiveMic.myanmar),
                  ),
                ),
              ],
            ),
          ],
        ),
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
            Icon(
              Icons.graphic_eq_rounded,
              size: 40,
              color: SakarColors.textMuted,
            ),
            SizedBox(height: 10),
            Text(
              'Live နှိပ်ပြီး အပြန်အလှန် စကားပြောကြည့်ပါ',
              style: TextStyle(color: SakarColors.textSecondary, fontSize: 13),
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
              minHeight: 2,
              color: SakarColors.jadeGlow,
              backgroundColor: SakarColors.slateElevated,
            ),
          ),
        Expanded(
          child: ListView.separated(
            reverse: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: state.liveTranscript.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final turn =
                  state.liveTranscript[state.liveTranscript.length - 1 - idx];
              final alignRight = turn.isFromMyanmar;
              return Align(
                alignment:
                    alignRight ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.84,
                  ),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: alignRight
                        ? SakarColors.sakarJade.withValues(alpha: 0.14)
                        : SakarColors.slateSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: alignRight
                          ? SakarColors.jadeGlow.withValues(alpha: 0.35)
                          : SakarColors.hairlineDark,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        turn.sourceText,
                        style: const TextStyle(
                          fontSize: 13,
                          color: SakarColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        turn.translatedText,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: SakarColors.textPrimary,
                        ),
                      ),
                      if (turn.pronunciation != null &&
                          turn.pronunciation!.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          turn.pronunciation!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: SakarColors.jadeTint,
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
                                Icons.volume_up_outlined,
                                size: 17,
                                color: SakarColors.textSecondary,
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

class _MicButton extends StatelessWidget {
  final String label;
  final bool isRecording;
  final VoidCallback onPressed;

  const _MicButton({
    required this.label,
    required this.isRecording,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 13),
        backgroundColor: isRecording
            ? SakarColors.recordingCoral
            : SakarColors.slateSurface,
        foregroundColor:
            isRecording ? Colors.white : SakarColors.textPrimary,
        side: BorderSide(
          color: isRecording
              ? SakarColors.recordingCoral
              : SakarColors.hairlineDark,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      onPressed: onPressed,
      icon: Icon(
        isRecording ? Icons.stop_rounded : Icons.mic_none_rounded,
        size: 18,
      ),
      label: Text(label),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? SakarColors.sakarJade.withValues(alpha: 0.22)
              : SakarColors.slateElevated,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? SakarColors.jadeGlow.withValues(alpha: 0.6)
                : SakarColors.hairlineDark,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected
                ? SakarColors.jadeGlow
                : SakarColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PanelIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color? color;
  final VoidCallback? onPressed;

  const _PanelIcon({
    required this.tooltip,
    required this.icon,
    this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: tooltip,
      icon: Icon(
        icon,
        size: 18,
        color: color ?? SakarColors.textSecondary,
      ),
      onPressed: onPressed,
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
            ? SakarColors.sakarJade.withValues(alpha: 0.16)
            : SakarColors.slateSurface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: active
              ? SakarColors.jadeGlow.withValues(alpha: 0.5)
              : SakarColors.hairlineDark,
        ),
      ),
      child: IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: tooltip,
        icon: Icon(
          icon,
          size: 18,
          color: active ? SakarColors.jadeGlow : SakarColors.textSecondary,
        ),
        onPressed: onPressed,
      ),
    );
  }
}
