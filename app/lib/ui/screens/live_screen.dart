import 'dart:io';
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
  final ScrollController _foreignScroll = ScrollController();
  final ScrollController _myanmarScroll = ScrollController();
  _TypeDirection _typeDirection = _TypeDirection.myToForeign;
  bool _chatView = false;
  final FocusNode _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _writeController.dispose();
    _foreignScroll.dispose();
    _myanmarScroll.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _cycleDirection() {
    HapticFeedback.selectionClick();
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

  void _openFullscreen(
    String text,
    AppLanguage lang, {
    String? pronunciation,
  }) {
    if (text.trim().isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FullscreenCardScreen(
          text: text,
          language: lang,
          pronunciation: pronunciation,
        ),
      ),
    );
  }

  void _openModeSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: SakarColors.burmeseCard,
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in TranslateContext.values)
                        _FilterPill(
                          label: c.label,
                          selected: st.contextMode == c,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ctrl.setContextMode(c);
                          },
                        ),
                    ],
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
                          HapticFeedback.selectionClick();
                          if (st.toneMode != 'polite') ctrl.toggleToneMode();
                        },
                      ),
                      const SizedBox(width: 8),
                      _FilterPill(
                        label: 'ရင်းနှီး',
                        selected: st.toneMode == 'casual',
                        onTap: () {
                          HapticFeedback.selectionClick();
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
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ctrl.toggleSpeakerGender();
                          },
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'LIVE ပုံစံ',
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FilterPill(
                        label: 'အပြန်အလှန်',
                        selected: !st.simulMode,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ctrl.setSimulMode(false);
                        },
                      ),
                      _FilterPill(
                        label: 'နားထောင် (Simul)',
                        selected: st.simulMode,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ctrl.setSimulMode(true);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'LIVE အသံထွက်',
                    style: TextStyle(
                      fontSize: 12,
                      color: SakarColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FilterPill(
                        label: 'အသံဖွင့်',
                        selected: !st.liveSoundMuted,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (st.liveSoundMuted) ctrl.toggleLiveSoundMuted();
                        },
                      ),
                      _FilterPill(
                        label: 'အသံပိတ် (စာတန်းချည်း)',
                        selected: st.liveSoundMuted,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (!st.liveSoundMuted) ctrl.toggleLiveSoundMuted();
                        },
                      ),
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
    ref.listen<String?>(
      translatorControllerProvider.select((s) => s.errorMessage),
      (prev, next) {
        if (next != null && next.isNotEmpty && next != prev && mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                backgroundColor: SakarColors.burmeseCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: SakarColors.recordingCoral.withValues(alpha: 0.5),
                    width: 0.75,
                  ),
                ),
                content: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: SakarColors.recordingCoral,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        next,
                        style: const TextStyle(
                          color: SakarColors.textPrimary,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
        }
      },
    );

    final state = ref.watch(translatorControllerProvider);
    final ctrl = ref.read(translatorControllerProvider.notifier);
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 80;

    final dirLabel = switch (_typeDirection) {
      _TypeDirection.myToForeign => 'MY → ${state.foreignLang.shortCode}',
      _TypeDirection.foreignToMy => '${state.foreignLang.shortCode} → MY',
      _TypeDirection.autoToMy => 'AUTO',
    };

    final baseModeSummary = state.foreignLang.apiCode == 'th' &&
            state.toneMode == 'polite'
        ? '${state.contextMode.label} · ${state.speakerGender == 'male' ? 'ครับ' : 'ค่ะ'}'
        : '${state.contextMode.label} · ${state.toneMode == 'polite' ? 'ယဉ်ကျေး' : 'ရင်းနှီး'}';
    final modeSummary = state.simulMode ? 'Simul · $baseModeSummary' : baseModeSummary;

    return Container(
      decoration: SakarColors.topGlowBackground,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Column(
          children: [
            // 1. Clean Top Header Bar (Single Row, Calm & Uncluttered)
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: SakarColors.foreignCard,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: SakarColors.subtleBorder,
                        width: 0.75,
                      ),
                    ),
                    child: Row(
                      children: AppLanguages.foreignLanguages.map((lang) {
                        final selected =
                            lang.apiCode == state.foreignLang.apiCode;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ctrl.setForeignLanguage(lang);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              decoration: BoxDecoration(
                                color: selected
                                    ? SakarColors.sakarJade
                                        .withValues(alpha: 0.35)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                lang.shortCode,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  letterSpacing: 0.3,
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
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: modeSummary,
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: state.contextMode != TranslateContext.daily ||
                            state.toneMode == 'casual' ||
                            state.simulMode ||
                            state.liveSoundMuted
                        ? SakarColors.jadeGlow
                        : SakarColors.textSecondary,
                  ),
                  onPressed: _openModeSheet,
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: _chatView ? 'Split မြင်ကွင်း' : 'Chat မှတ်တမ်း',
                  icon: Icon(
                    _chatView
                        ? Icons.view_agenda_outlined
                        : Icons.chat_bubble_outline_rounded,
                    size: 20,
                    color: _chatView
                        ? SakarColors.jadeGlow
                        : SakarColors.textSecondary,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _chatView = !_chatView);
                  },
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '180° လှည့်ရန်',
                  icon: Icon(
                    Icons.screen_rotation_outlined,
                    size: 20,
                    color: state.flipTopPanel
                        ? SakarColors.jadeGlow
                        : SakarColors.textSecondary,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    ctrl.toggleFlipTop();
                  },
                ),
              ],
            ),
            if (state.liveModeActive) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: SakarColors.foreignCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: SakarColors.recordingCoral.withValues(alpha: 0.4),
                    width: 0.75,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: SakarColors.recordingCoral,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        state.simulMode
                            ? 'Simul · ${state.foreignLang.shortCode} → MY'
                            : 'LIVE · MY ⇄ ${state.foreignLang.shortCode}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: SakarColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ctrl.setSimulMode(!state.simulMode);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: state.simulMode
                              ? SakarColors.sakarJade.withValues(alpha: 0.3)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: state.simulMode
                                ? SakarColors.jadeGlow.withValues(alpha: 0.55)
                                : SakarColors.subtleBorder,
                            width: 0.75,
                          ),
                        ),
                        child: Text(
                          state.simulMode ? 'Simul' : 'အပြန်အလှန်',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: state.simulMode
                                ? SakarColors.jadeGlow
                                : SakarColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ctrl.toggleLiveSoundMuted();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: state.liveSoundMuted
                              ? SakarColors.recordingCoral.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: state.liveSoundMuted
                                ? SakarColors.recordingCoral.withValues(alpha: 0.55)
                                : SakarColors.subtleBorder,
                            width: 0.75,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              state.liveSoundMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              size: 13,
                              color: state.liveSoundMuted
                                  ? SakarColors.recordingCoral
                                  : SakarColors.textSecondary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              state.liveSoundMuted ? 'အသံပိတ်' : 'အသံဖွင့်',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: state.liveSoundMuted
                                    ? SakarColors.recordingCoral
                                    : SakarColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),

            // 2. Spacious Tonal Translation Cards (No dividers, zero clipping)
            if (_chatView)
              Expanded(child: _buildChatTranscript(context, state, ctrl))
            else ...[
              // Top Card: Foreign Language (#102026)
              if (!keyboardOpen || _typeDirection != _TypeDirection.myToForeign)
                Expanded(
                  child: Transform.rotate(
                    angle: state.flipTopPanel ? math.pi : 0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: SakarColors.foreignCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: state.activeMic == ActiveMic.foreign
                              ? SakarColors.jadeGlow
                              : SakarColors.subtleBorder,
                          width: state.activeMic == ActiveMic.foreign ? 1.2 : 0.75,
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Text(
                                      state.foreignLang.nativeName,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: SakarColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: GestureDetector(
                                        onTap: _openModeSheet,
                                        child: Text(
                                          '· $modeSummary',
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: SakarColors.jadeGlow,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (state.foreignText.isNotEmpty) ...[
                                _PanelIcon(
                                  tooltip: 'AI ရှင်းပြချက်',
                                  icon: Icons.auto_awesome_outlined,
                                  color: SakarColors.jadeGlow,
                                  onPressed: () => showUnderstandSheet(
                                    context,
                                    ref,
                                    text: state.foreignText,
                                    contextMode: state.contextMode.apiValue,
                                  ),
                                ),
                                _PanelIcon(
                                  tooltip: 'Copy',
                                  icon: Icons.copy_rounded,
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    Clipboard.setData(
                                      ClipboardData(text: state.foreignText),
                                    );
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text('Copy ကူးပြီးပါပြီ'),
                                          duration: Duration(seconds: 1),
                                        ),
                                      );
                                  },
                                ),
                              ],
                              _PanelIcon(
                                tooltip: 'အသံဖွင့်ရန်',
                                icon: Icons.volume_up_outlined,
                                onPressed: () => ctrl.speakForeign(),
                              ),
                              _PanelIcon(
                                tooltip: '0.75x ဖြည်းဖြည်းဖတ်ရန်',
                                icon: Icons.slow_motion_video_rounded,
                                onPressed: () =>
                                    ctrl.speakForeign(overrideSpeed: 0.75),
                              ),
                              _PanelIcon(
                                tooltip: 'မျက်နှာပြင်အပြည့်',
                                icon: Icons.open_in_full_rounded,
                                onPressed: () => _openFullscreen(
                                  state.foreignText,
                                  state.foreignLang,
                                  pronunciation: state.foreignPronunciation,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: Stack(
                              children: [
                                Scrollbar(
                                  controller: _foreignScroll,
                                  thumbVisibility:
                                      state.foreignText.length > 60,
                                  child: SingleChildScrollView(
                                    controller: _foreignScroll,
                                    padding: const EdgeInsets.only(
                                      right: 6,
                                      bottom: 16,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          state.foreignText.isEmpty
                                              ? '${state.foreignLang.shortCode} သို့မဟုတ် မြန်မာ စကားပြောပါ…'
                                              : state.foreignText,
                                          style: TextStyle(
                                            fontSize: state.foreignText.isEmpty
                                                ? 14.5
                                                : (state.foreignText.length > 70
                                                    ? 16.0
                                                    : 18.5),
                                            height: 1.45,
                                            fontWeight:
                                                state.foreignText.isEmpty
                                                    ? FontWeight.w400
                                                    : FontWeight.w500,
                                            color: state.foreignText.isEmpty
                                                ? SakarColors.textMuted
                                                : SakarColors.textPrimary,
                                          ),
                                        ),
                                        if (state.foreignPronunciation !=
                                                null &&
                                            state.foreignPronunciation!
                                                .isNotEmpty) ...[
                                          const SizedBox(height: 5),
                                          Text(
                                            state.foreignPronunciation!,
                                            style: const TextStyle(
                                              fontSize: 12.5,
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
                                if (state.foreignText.isNotEmpty)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    height: 18,
                                    child: IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              SakarColors.foreignCard
                                                  .withValues(alpha: 0),
                                              SakarColors.foreignCard,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (state.isTranslating)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: SakarColors.jadeGlow,
                    backgroundColor: SakarColors.slateElevated,
                  ),
                )
              else
                const SizedBox(height: 8),

              // Bottom Card: Burmese Hero (#13262D, Warm Gold Subtitle)
              if (!keyboardOpen || _typeDirection == _TypeDirection.myToForeign)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: SakarColors.burmeseCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: state.activeMic == ActiveMic.myanmar
                            ? SakarColors.jadeGlow
                            : SakarColors.subtleBorder,
                        width: state.activeMic == ActiveMic.myanmar ? 1.2 : 0.75,
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Text(
                                    'မြန်မာ',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: SakarColors.textPrimary,
                                    ),
                                  ),
                                  if (state.engine.isNotEmpty && !state.lastWasCached)
                                    Flexible(child: Text(' · ${state.engine}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11, color: SakarColors.jadeGlow))),
                                  if (state.lastWasOfflineAi &&
                                      state.myanmarText.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    const Flexible(
                                      child: Text(
                                        '· Offline AI',
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: SakarColors.jadeGlow,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ] else if (state.lastWasCached &&
                                      state.myanmarText.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    const Flexible(
                                      child: Text(
                                        '· Cached',
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                        style: TextStyle(
                                          color: SakarColors.textMuted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (state.offlineBurmeseVoiceReady &&
                                state.myanmarText.isNotEmpty)
                              _PanelIcon(
                                tooltip: 'မြန်မာအသံဖွင့်ရန်',
                                icon: Icons.volume_up_outlined,
                                color: SakarColors.amberSubtitle,
                                onPressed: () => ctrl.speakMyanmar(),
                              ),
                            if (state.foreignText.isNotEmpty ||
                                state.myanmarText.isNotEmpty)
                              _PanelIcon(
                                tooltip: 'စာရှင်းရန်',
                                icon: Icons.close_rounded,
                                onPressed: ctrl.clearTexts,
                              ),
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
                                      HapticFeedback.lightImpact();
                                      Clipboard.setData(
                                        ClipboardData(text: state.myanmarText),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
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
                        const SizedBox(height: 4),
                        Expanded(
                          child: Stack(
                            children: [
                              Scrollbar(
                                controller: _myanmarScroll,
                                thumbVisibility: state.myanmarText.length > 60,
                                child: SingleChildScrollView(
                                  controller: _myanmarScroll,
                                  padding: const EdgeInsets.only(
                                    right: 6,
                                    bottom: 16,
                                  ),
                                  child: Text(
                                    state.myanmarText.isEmpty
                                        ? 'မြန်မာဘာသာပြန် ဒီမှာ ပေါ်ပါမည်\nအောက်က အလယ်ခလုတ်နှိပ်ပြီး အပြန်အလှန် စကားပြောပါ'
                                        : state.myanmarText,
                                    style: TextStyle(
                                      fontSize: state.myanmarText.isEmpty
                                          ? 14.5
                                          : (state.myanmarText.length > 70
                                                  ? (state.burmeseFontSize - 2)
                                                  : state.burmeseFontSize)
                                              .clamp(14.0, 28.0),
                                      height: 1.5,
                                      fontWeight: state.myanmarText.isEmpty
                                          ? FontWeight.w400
                                          : FontWeight.w500,
                                      color: state.myanmarText.isEmpty
                                          ? SakarColors.textMuted
                                          : SakarColors.amberSubtitle,
                                    ),
                                  ),
                                ),
                              ),
                              if (state.myanmarText.isNotEmpty)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  height: 18,
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            SakarColors.burmeseCard
                                                .withValues(alpha: 0),
                                            SakarColors.burmeseCard,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],

            const SizedBox(height: 8),

            // 4. Sleek Unified Type/Paste Pill Bar (Single Container, No Box Soup)
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: SakarColors.foreignCard,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: SakarColors.subtleBorder,
                  width: 0.75,
                ),
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _cycleDirection,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: SakarColors.sakarJade.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        dirLabel,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: SakarColors.jadeGlow,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _writeController,
                      focusNode: _inputFocus,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submitTyped(),
                      style: const TextStyle(
                        fontSize: 14,
                        color: SakarColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: _inputFocus.hasFocus ? null : 'စာရိုက် / Paste…',
                        hintStyle: const TextStyle(
                          color: SakarColors.textMuted,
                          fontSize: 13.5,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.only(left: 6),
                      ),
                    ),
                  ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _writeController,
                    builder: (_, val, __) => val.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 28,
                              minHeight: 28,
                            ),
                            visualDensity: VisualDensity.compact,
                            tooltip: 'ရှင်းရန်',
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 17,
                              color: SakarColors.textMuted,
                            ),
                            onPressed: () => _writeController.clear(),
                          ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: _submitTyped,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: SakarColors.jadeGlow,
                      ),
                      child: const Icon(
                        Icons.arrow_upward_rounded,
                        size: 19,
                        color: SakarColors.obsidianCanvas,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // 5. Equal 50/50 Push-to-Talk Mic Buttons (Single LIVE Orb is in the Dock!)
            Row(
              children: [
                Expanded(
                  child: _MicButton(
                    label: '${state.foreignLang.shortCode} ပြော',
                    accentColor: SakarColors.jadeGlow,
                    isRecording: state.activeMic == ActiveMic.foreign,
                    onPressed: () => ctrl.toggleMic(ActiveMic.foreign),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MicButton(
                    label: 'မြန်မာ ပြော',
                    accentColor: SakarColors.amberSubtitle,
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

  Future<void> _export(String action, TranslatorState state) async {
    if (ref.read(translateApiProvider).privateMode) return;
    final text = state.liveTranscript.map((t) =>
      '${t.sourceText}\n${t.translatedText}').join('\n\n');
    try {
      if (action == 'copy') {
        await Clipboard.setData(ClipboardData(text: text));
      } else {
        final ok = await const MethodChannel('sakar/export').invokeMethod<bool>(action, text);
        if (ok != true || action == 'share') return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'copy' ? 'ကူးပြီးပါပြီ' : 'သိမ်းပြီးပါပြီ')));
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('သိမ်းမရပါ။ ထပ်စမ်းပါ။')));
      }
    }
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
              'အောက်ခြေအလယ်မှ Live နှိပ်ပြီး စကားပြောကြည့်ပါ',
              style: TextStyle(color: SakarColors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Row(children: [
          Expanded(child: Text(ref.read(translateApiProvider).privateMode
              ? 'သီးသန့် • Offline' : '${state.liveTranscript.length} စကားတွဲ')),
          if (!ref.read(translateApiProvider).privateMode)
            PopupMenuButton<String>(
              tooltip: 'စကားဝိုင်း သိမ်းရန်',
              icon: const Icon(Icons.ios_share),
              onSelected: (action) => _export(action, state),
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'copy', child: Text('အားလုံးကူးရန်')),
                if (Platform.isAndroid) ...const [
                  PopupMenuItem(value: 'share', child: Text('မျှဝေရန်')),
                  PopupMenuItem(value: 'pdf', child: Text('PDF')),
                  PopupMenuItem(value: 'txt', child: Text('TXT')),
                ],
              ],
            ),
          IconButton(onPressed: () {
            ctrl.stopLiveMode();
            ctrl.clearTranscript();
          }, tooltip: 'ရှင်းရန်',
            icon: const Icon(Icons.clear_all)),
        ]),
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
                        ? SakarColors.burmeseCard
                        : SakarColors.foreignCard,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: alignRight
                          ? SakarColors.jadeGlow.withValues(alpha: 0.25)
                          : SakarColors.subtleBorder,
                      width: 0.75,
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
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.5,
                          fontWeight: FontWeight.w500,
                          color: alignRight
                              ? SakarColors.textPrimary
                              : SakarColors.amberSubtitle,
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
  final Color accentColor;
  final bool isRecording;
  final VoidCallback onPressed;

  const _MicButton({
    required this.label,
    required this.accentColor,
    required this.isRecording,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: isRecording
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFF87171),
                  SakarColors.recordingCoral,
                ],
              )
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1B353F),
                  Color(0xFF12252C),
                ],
              ),
        border: Border.all(
          color: isRecording
              ? SakarColors.recordingCoral
              : Colors.white.withValues(alpha: 0.13),
          width: 0.85,
        ),
        boxShadow: [
          isRecording
              ? BoxShadow(
                  color: SakarColors.recordingCoral.withValues(alpha: 0.38),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                )
              : const BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 12,
                  offset: Offset(0, 5),
                ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: () {
            HapticFeedback.lightImpact();
            onPressed();
          },
          child: SizedBox(
            height: 50,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isRecording
                        ? Colors.white.withValues(alpha: 0.22)
                        : accentColor.withValues(alpha: 0.15),
                  ),
                  child: Icon(
                    isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 16,
                    color: isRecording ? Colors.white : accentColor,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: SakarColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
              ? SakarColors.sakarJade.withValues(alpha: 0.25)
              : SakarColors.foreignCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? SakarColors.jadeGlow.withValues(alpha: 0.5)
                : SakarColors.subtleBorder,
            width: 0.75,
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
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
