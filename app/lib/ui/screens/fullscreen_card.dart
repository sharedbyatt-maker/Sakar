import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/languages.dart';
import '../../core/sakar_theme.dart';
import '../../state/translator_controller.dart';

/// Fullscreen card to show to a taxi driver, shopkeeper, or doctor.
/// Automatically adapts font size and alignment to text length, with A-/A+,
/// Copy, optional pronunciation guide, and 0.75x / normal TTS controls.
class FullscreenCardScreen extends ConsumerStatefulWidget {
  final String text;
  final AppLanguage language;
  final String? pronunciation;

  const FullscreenCardScreen({
    super.key,
    required this.text,
    required this.language,
    this.pronunciation,
  });

  @override
  ConsumerState<FullscreenCardScreen> createState() =>
      _FullscreenCardScreenState();
}

class _FullscreenCardScreenState extends ConsumerState<FullscreenCardScreen> {
  final ScrollController _scrollController = ScrollController();
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    final len = widget.text.trim().length;
    if (len <= 30) {
      _fontSize = 34.0;
    } else if (len <= 90) {
      _fontSize = 26.0;
    } else if (len <= 200) {
      _fontSize = 21.0;
    } else {
      _fontSize = 18.0;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _adjustFont(double delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _fontSize = (_fontSize + delta).clamp(14.0, 48.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.read(translatorControllerProvider.notifier);
    final offlineBurmeseVoiceReady = ref.watch(
      translatorControllerProvider.select((s) => s.offlineBurmeseVoiceReady),
    );
    final isMyanmar = widget.language.apiCode == 'my';
    final canSpeak = widget.language.supportsNativeTts ||
        (isMyanmar && offlineBurmeseVoiceReady);
    final isShort = widget.text.trim().length <= 90;
    final align = isShort ? TextAlign.center : TextAlign.start;
    final pron = widget.pronunciation?.trim() ?? '';

    final contentColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isShort ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      children: [
        SelectableText(
          widget.text,
          textAlign: align,
          style: TextStyle(
            fontSize: _fontSize,
            height: isMyanmar ? 1.55 : 1.45,
            fontWeight: FontWeight.w600,
            color:
                isMyanmar ? SakarColors.amberSubtitle : SakarColors.textPrimary,
          ),
        ),
        if (pron.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Divider(
            height: 1,
            thickness: 0.75,
            color: SakarColors.subtleBorder,
          ),
          const SizedBox(height: 12),
          SelectableText(
            pron,
            textAlign: align,
            style: TextStyle(
              fontSize: (_fontSize * 0.68).clamp(13.0, 20.0),
              height: 1.45,
              fontWeight: FontWeight.w500,
              color: SakarColors.jadeTint,
            ),
          ),
        ],
      ],
    );

    return Scaffold(
      backgroundColor: SakarColors.obsidianCanvas,
      body: Container(
        decoration: SakarColors.topGlowBackground,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              children: [
                // Top bar: language label + A-/A+ + close
                Row(
                  children: [
                    Text(
                      '${widget.language.flag} ${widget.language.nativeName}',
                      style: const TextStyle(
                        color: SakarColors.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    _TopActionIcon(
                      tooltip: 'စာလုံးသေး',
                      icon: Icons.text_decrease_rounded,
                      onPressed: () => _adjustFont(-2),
                    ),
                    _TopActionIcon(
                      tooltip: 'စာလုံးကြီး',
                      icon: Icons.text_increase_rounded,
                      onPressed: () => _adjustFont(2),
                    ),
                    const SizedBox(width: 4),
                    _TopActionIcon(
                      tooltip: 'ပိတ်ရန်',
                      icon: Icons.close_rounded,
                      size: 24,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Scrollable body
                Expanded(
                  child: Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 4,
                          ),
                          child: isShort
                              ? ConstrainedBox(
                                  constraints: BoxConstraints(
                                    minHeight:
                                        (constraints.maxHeight - 32).clamp(
                                      0.0,
                                      double.infinity,
                                    ),
                                  ),
                                  child: Center(child: contentColumn),
                                )
                              : contentColumn,
                        );
                      },
                    ),
                  ),
                ),

                // Bottom action bar: Copy + optional 0.75x & Speak
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: SakarColors.foreignCard,
                          foregroundColor: SakarColors.textPrimary,
                          side: const BorderSide(
                            color: SakarColors.subtleBorder,
                            width: 0.75,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Clipboard.setData(ClipboardData(text: widget.text));
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text('Copy ကူးပြီးပါပြီ'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copy'),
                      ),
                      if (canSpeak) ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: SakarColors.foreignCard,
                            foregroundColor: SakarColors.jadeGlow,
                            side: const BorderSide(
                              color: SakarColors.subtleBorder,
                              width: 0.75,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                          ),
                          onPressed: () => ctrl.speakPhrase(
                            widget.text,
                            widget.language,
                            overrideSpeed: 0.75,
                          ),
                          icon: const Icon(
                            Icons.slow_motion_video_rounded,
                            size: 18,
                          ),
                          label: const Text('0.75x'),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SakarColors.jadeGlow,
                            foregroundColor: SakarColors.obsidianCanvas,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          onPressed: () =>
                              ctrl.speakPhrase(widget.text, widget.language),
                          icon: const Icon(Icons.volume_up_rounded, size: 19),
                          label: const Text(
                            'အသံဖွင့်',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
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

class _TopActionIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final double size;
  final VoidCallback onPressed;

  const _TopActionIcon({
    required this.tooltip,
    required this.icon,
    this.size = 20,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: size, color: SakarColors.textSecondary),
      onPressed: onPressed,
    );
  }
}
