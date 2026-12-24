import 'package:flutter/material.dart';

/// Sakar Professional Dark-Teal Design System v4.0
/// Tonal elevation (#091418 -> #102026 -> #13262D) with ultra-subtle 0.5px hairlines.
class SakarColors {
  SakarColors._();

  // Brand Surfaces (Tonal Hierarchy)
  static const Color obsidianCanvas = Color(0xFF091418);
  static const Color topGlow = Color(0xFF0E3439);
  static const Color adaptiveIconBg = Color(0xFF091418);
  static const Color foreignCard = Color(0xFF102026);
  static const Color burmeseCard = Color(0xFF13262D);
  static const Color dockSurface = Color(0xFF0F1E24);
  static const Color slateSurface = Color(0xFF102026);
  static const Color slateElevated = Color(0xFF162C34);
  static const Color hairlineDark = Color(0x0FFFFFFF); // ~6% white ultra-subtle hairline
  static const Color elevatedTeal = Color(0xFF112A30);
  static const double dockClearance = 112;
  static const Color subtleBorder = Color(0x0FFFFFFF); // ~6% white ultra-subtle hairline

  // Typography Neutrals
  static const Color textPrimary = Color(0xFFF8FAFC);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Signature Teal Accent
  static const Color sakarJade = Color(0xFF0F766E);
  static const Color jadeGlow = Color(0xFF2DD4BF);
  static const Color jadeTint = Color(0xFF5EEAD4);

  // Semantic
  static const Color bridgeCobalt = Color(0xFF172D38);
  static const Color cobaltActive = Color(0xFF1E3A44);
  static const Color cobaltGlow = Color(0xFF7DD3FC);
  static const Color warmAmber = Color(0xFFF59E0B);
  static const Color amberSubtitle = Color(0xFFFDE68A); // Warm gold Burmese subtitle
  static const Color recordingCoral = Color(0xFFEF4444);
  static const Color cacheMint = Color(0xFF10B981);

  /// Lightweight top radial glow decoration (zero BackdropFilter, 60fps on low-RAM devices).
  static const BoxDecoration topGlowBackground = BoxDecoration(
    gradient: RadialGradient(
      center: Alignment(0.0, -1.05),
      radius: 1.0,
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
      fontFamily: 'PlusJakartaSans',
      fontFamilyFallback: const ['NotoSansMyanmar'],
      colorScheme: colorScheme,
      scaffoldBackgroundColor: SakarColors.obsidianCanvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontFamilyFallback: ['NotoSansMyanmar'],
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
          side: const BorderSide(color: SakarColors.subtleBorder, width: 0.75),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: SakarColors.subtleBorder,
        thickness: 0.5,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SakarColors.slateElevated,
        selectedColor: SakarColors.sakarJade.withValues(alpha: 0.28),
        side: const BorderSide(color: SakarColors.subtleBorder, width: 0.5),
        labelStyle: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontFamilyFallback: ['NotoSansMyanmar'],
          fontSize: 12,
          color: SakarColors.textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
