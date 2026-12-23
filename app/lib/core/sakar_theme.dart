import 'package:flutter/material.dart';

/// Sakar Flagship Dark-Teal Design System v3.0
/// Deep teal-black (#091418) + subtle top glow (#0F353A) + elevated (#112228) + 1px (#1E3A44).
class SakarColors {
  SakarColors._();

  // Brand Surfaces
  static const Color obsidianCanvas = Color(0xFF091418);
  static const Color topGlow = Color(0xFF0F353A);
  static const Color adaptiveIconBg = Color(0xFF091418);
  static const Color slateSurface = Color(0xFF112228);
  static const Color slateElevated = Color(0xFF162C34);
  static const Color hairlineDark = Color(0xFF1E3A44);

  // Typography Neutrals
  static const Color textPrimary = Color(0xFFF3F8F9);
  static const Color textSecondary = Color(0xFF94B0B7);
  static const Color textMuted = Color(0xFF5D7B84);

  // Signature Teal Accent
  static const Color sakarJade = Color(0xFF0F766E);
  static const Color jadeGlow = Color(0xFF2DD4BF);
  static const Color jadeTint = Color(0xFF5EEAD4);

  // Semantic (used sparingly for active states only)
  static const Color bridgeCobalt = Color(0xFF172D38);
  static const Color cobaltActive = Color(0xFF1E3A44);
  static const Color cobaltGlow = Color(0xFF7DD3FC);
  static const Color warmAmber = Color(0xFFF59E0B);
  static const Color amberSubtitle = Color(0xFFF8FAFC);
  static const Color recordingCoral = Color(0xFFEF4444);
  static const Color cacheMint = Color(0xFF10B981);

  /// Lightweight top radial glow decoration (zero BackdropFilter, 60fps on low-RAM devices).
  static const BoxDecoration topGlowBackground = BoxDecoration(
    gradient: RadialGradient(
      center: Alignment(0.0, -1.1),
      radius: 1.05,
      colors: [topGlow, obsidianCanvas],
      stops: [0.0, 0.72],
    ),
  );
}

class SakarTheme {
  SakarTheme._();

  static ThemeData get dark {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: SakarColors.sakarJade,
      brightness: Brightness.dark,
      primary: SakarColors.jadeGlow,
      secondary: SakarColors.cobaltGlow,
      surface: SakarColors.slateSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: SakarColors.obsidianCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: SakarColors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: SakarColors.slateSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: SakarColors.hairlineDark, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: SakarColors.hairlineDark,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SakarColors.slateElevated,
        selectedColor: SakarColors.sakarJade.withValues(alpha: 0.28),
        side: const BorderSide(color: SakarColors.hairlineDark),
        labelStyle: const TextStyle(
          fontSize: 12,
          color: SakarColors.textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
