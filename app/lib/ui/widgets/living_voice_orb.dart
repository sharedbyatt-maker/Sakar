import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/sakar_theme.dart';

enum VoiceOrbState { idle, listening, translating, speaking }

/// Lightweight 60fps Living Voice Orb (single AnimationController + CustomPainter, zero shaders/blur).
class LivingVoiceOrb extends StatefulWidget {
  final VoiceOrbState orbState;
  final double size;
  final VoidCallback? onTap;

  const LivingVoiceOrb({
    super.key,
    required this.orbState,
    this.size = 76,
    this.onTap,
  });

  @override
  State<LivingVoiceOrb> createState() => _LivingVoiceOrbState();
}

class _LivingVoiceOrbState extends State<LivingVoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isListening = widget.orbState == VoiceOrbState.listening;
    final isTranslating = widget.orbState == VoiceOrbState.translating;
    final isSpeaking = widget.orbState == VoiceOrbState.speaking;

    final IconData centerIcon = isListening
        ? Icons.stop_rounded
        : isTranslating
            ? Icons.sync_rounded
            : isSpeaking
                ? Icons.volume_up_rounded
                : Icons.graphic_eq_rounded;

    final Color coreColor = isListening
        ? SakarColors.recordingCoral
        : isSpeaking
            ? SakarColors.warmAmber
            : SakarColors.jadeGlow;

    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _VoiceOrbPainter(
                progress: _controller.value,
                orbState: widget.orbState,
                accentColor: coreColor,
              ),
              child: Center(
                child: Container(
                  width: widget.size * 0.56,
                  height: widget.size * 0.56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isListening
                        ? SakarColors.recordingCoral
                        : SakarColors.slateElevated,
                    border: Border.all(
                      color: coreColor.withValues(alpha: 0.7),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    centerIcon,
                    size: widget.size * 0.28,
                    color: isListening ? Colors.white : coreColor,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VoiceOrbPainter extends CustomPainter {
  final double progress;
  final VoiceOrbState orbState;
  final Color accentColor;

  _VoiceOrbPainter({
    required this.progress,
    required this.orbState,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;

    if (orbState == VoiceOrbState.idle) {
      final breath = 0.5 + 0.5 * math.sin(progress * 2 * math.pi);
      final r = maxR * (0.72 + 0.1 * breath);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = accentColor.withValues(alpha: 0.22 + 0.18 * breath);
      canvas.drawCircle(center, r, paint);
    } else if (orbState == VoiceOrbState.listening) {
      for (var i = 0; i < 2; i++) {
        final p = (progress + i * 0.5) % 1.0;
        final r = maxR * (0.58 + 0.40 * p);
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = accentColor.withValues(alpha: (1.0 - p) * 0.65);
        canvas.drawCircle(center, r, paint);
      }
    } else if (orbState == VoiceOrbState.translating) {
      final rect = Rect.fromCircle(center: center, radius: maxR * 0.82);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..color = accentColor.withValues(alpha: 0.85);
      canvas.drawArc(rect, progress * 2 * math.pi, math.pi * 1.15, false, paint);
    } else {
      final pulse = 0.5 + 0.5 * math.sin(progress * 4 * math.pi);
      final r = maxR * (0.74 + 0.14 * pulse);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = accentColor.withValues(alpha: 0.35 + 0.35 * pulse);
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceOrbPainter old) =>
      old.progress != progress || old.orbState != orbState;
}
