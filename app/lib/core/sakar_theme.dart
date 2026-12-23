import 'package:flutter/material.dart';

/// Sakar (စကား) Brand Design System v1.0
/// Acoustic Dual-Voice Architecture: Sakar Jade (MY) <-> Bridge Cobalt (EN/TH/JP/CN) + Warm Amber Pulse
class SakarColors {
  SakarColors._();

  // Brand Core
  static const Color sakarJade = Color(0xFF0F766E);       // Primary Myanmar speaker anchor
  static const Color jadeGlow = Color(0xFF14B8A6);        // Active mic / primary CTA
  static const Color jadeTint = Color(0xFF80CBC4);        // Phrasebook & soft teal highlights

  static const Color bridgeCobalt = Color(0xFF1E3A5F);    // Foreign speaker panel surface
  static const Color cobaltActive = Color(0xFF2563EB);    // Foreign speaker active accent
  static const Color cobaltGlow = Color(0xFF60A5FA);      // Foreign speaker live waveform

  static const Color warmAmber = Color(0xFFF59E0B);       // Live translation spark / badges
  static const Color amberSubtitle = Color(0xFFFFE082);   // High-contrast Burmese subtitle

  // Dark-First OLED Surfaces
  static const Color obsidianCanvas = Color(0xFF090E13);  // App scaffold background
  static const Color adaptiveIconBg = Color(0xFF091418);  // Android adaptive icon background
  static const Color slateSurface = Color(0xFF121B22);    // Card surface
  static const Color slateElevated = Color(0xFF1B2832);   // Chips, search bars, inputs
  static const Color hairlineDark = Color(0xFF243442);    // Subtle 1px dividers

  // Semantic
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
      tertiary: SakarColors.amberSubtitle,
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
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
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
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: SakarColors.obsidianCanvas,
        surfaceTintColor: Colors.transparent,
        indicatorColor: SakarColors.sakarJade.withValues(alpha: 0.30),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? SakarColors.jadeGlow : Colors.white60,
            size: 22,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? SakarColors.jadeGlow : Colors.white60,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SakarColors.slateElevated,
        selectedColor: SakarColors.sakarJade,
        side: const BorderSide(color: SakarColors.hairlineDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
