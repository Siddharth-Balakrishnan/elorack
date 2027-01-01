import 'package:flutter/material.dart';
import 'obsidian_colors.dart';

/// Local bundled typography system:
/// - Inter: primary UI typography
/// - JetBrains Mono: SKUs, technical metadata, specs, quantities
/// - Caveat: handwritten sticky notes, warning stickers, maker easter eggs
class ObsidianTypography {
  ObsidianTypography._();

  static const String sansFamily = 'Inter';
  static const String monoFamily = 'JetBrainsMono';
  static const String handFamily = 'Caveat';

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle sans({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = ObsidianColors.textPrimary,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: sansFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w400,
    Color color = ObsidianColors.textMuted,
    double? height,
    double letterSpacing = 0.0,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: const [sansFamily, 'Roboto', 'Noto Sans', 'sans-serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFeatures,
    );
  }

  static TextStyle hand({
    double fontSize = 18,
    FontWeight fontWeight = FontWeight.w700,
    Color color = ObsidianColors.stickyInk,
    double? height,
    double letterSpacing = 0.2,
  }) {
    return TextStyle(
      fontFamily: handFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextTheme buildTextTheme() {
    return TextTheme(
      displayLarge: sans(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        color: ObsidianColors.textPrimary,
        letterSpacing: -1.1,
        height: 1.05,
      ),
      displayMedium: sans(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        color: ObsidianColors.textPrimary,
        letterSpacing: -0.9,
        height: 1.08,
      ),
      displaySmall: sans(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: ObsidianColors.textPrimary,
        letterSpacing: -0.6,
        height: 1.12,
      ),
      headlineLarge: sans(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: ObsidianColors.textPrimary,
        letterSpacing: -0.4,
      ),
      headlineMedium: sans(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: ObsidianColors.textPrimary,
        letterSpacing: -0.2,
      ),
      titleLarge: sans(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: ObsidianColors.textPrimary,
        letterSpacing: -0.15,
      ),
      titleMedium: sans(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: ObsidianColors.textPrimary,
      ),
      bodyLarge: sans(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: ObsidianColors.textPrimary,
        height: 1.4,
      ),
      bodyMedium: sans(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: ObsidianColors.textSecondary,
        height: 1.38,
      ),
      bodySmall: sans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: ObsidianColors.textMuted,
        height: 1.3,
      ),
      labelLarge: sans(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: ObsidianColors.textPrimary,
      ),
      labelMedium: sans(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: ObsidianColors.textSecondary,
      ),
      labelSmall: sans(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: ObsidianColors.textMuted,
      ),
    );
  }
}
