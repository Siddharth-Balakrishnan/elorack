import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_typography.dart';

/// Shared typographic helpers delegating to bundled local fonts
/// (Inter, JetBrains Mono, Caveat).
class AppTypography {
  AppTypography._();

  static const List<FontFeature> tabularFeatures =
      ObsidianTypography.tabularFeatures;

  static TextStyle mono({
    double fontSize = 11.5,
    FontWeight fontWeight = FontWeight.w400,
    Color color = ObsidianColors.textMuted,
    double letterSpacing = 0.0,
  }) {
    return ObsidianTypography.mono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle tabular({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) {
    return ObsidianTypography.sans(
      fontSize: fontSize ?? 14,
      fontWeight: fontWeight ?? FontWeight.w400,
      color: color ?? ObsidianColors.textPrimary,
      height: height,
    ).copyWith(fontFeatures: tabularFeatures);
  }

  /// Formats stored locations like "Bin A1 • Shelf 1" into compact "Bin A1 · S1".
  static String formatLocation(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed
        .replaceAll(RegExp(r'\s*[•·]\s*Shelf\s*', caseSensitive: false), ' · S')
        .replaceAll(RegExp(r'\s*•\s*'), ' · ')
        .replaceAll(RegExp(r'\s*·\s*'), ' · ');
  }

  static String units(int count) => count == 1 ? '1 unit' : '$count units';

  static String partTypes(int count) => count == 1 ? '1 part' : '$count parts';
}
