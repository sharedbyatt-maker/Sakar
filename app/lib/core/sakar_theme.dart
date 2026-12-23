import 'package:flutter/material.dart';

/// Sakar Minimalist Professional Dark Design System v2.0
/// Disciplined neutral obsidian surfaces + single signature Jade accent.
class SakarColors {
  SakarColors._();

  // Neutral Dark Surfaces (90% of UI)
  static const Color obsidianCanvas = Color(0xFF0A0D10);
  static const Color adaptiveIconBg = Color(0xFF091418);
  static const Color slateSurface = Color(0xFF12161C);
  static const Color slateElevated = Color(0xFF191F27);
  static const Color hairlineDark = Color(0xFF232B35);

  // Typography Neutrals
  static const Color textPrimary = Color(0xFFF3F6F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Single Signature Accent (Sakar Jade)
  static const Color sakarJade = Color(0xFF0D9488);
  static const Color jadeGlow = Color(0xFF2DD4BF);
  static const Color jadeTint = Color(0xFF5EEAD4);

  // Subtle Secondary / Semantic (used sparingly)
  static const Color bridgeCobalt = Color(0xFF1E293B);
  static const Color cobaltActive = Color(0xFF334155);
  static const Color cobaltGlow = Color(0xFF93C5FD);
  static const Color warmAmber = Color(0xFFEAB308);
  static const Color amberSubtitle = Color(0xFFF8FAFC); // Crisp off-white for clean readability
  static const Color recordingCoral = Color(0xFFEF4444);
  static const Color cacheMint = Color(0xFF10B981);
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
        backgroundColor: SakarColors.obsidianCanvas,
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
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: SakarColors.hairlineDark, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: SakarColors.hairlineDark,
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: SakarColors.obsidianCanvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: SakarColors.sakarJade.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? SakarColors.jadeGlow : SakarColors.textMuted,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? SakarColors.textPrimary : SakarColors.textMuted,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SakarColors.slateElevated,
        selectedColor: SakarColors.sakarJade.withValues(alpha: 0.22),
        side: const BorderSide(color: SakarColors.hairlineDark),
        labelStyle: const TextStyle(
          fontSize: 12,
          color: SakarColors.textPrimary,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
