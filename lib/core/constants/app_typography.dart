import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Shared typographic helpers for precision hardware workbench aesthetics.
class AppTypography {
  AppTypography._();

  static const List<FontFeature> tabularFeatures = [
    FontFeature.tabularFigures(),
  ];

  /// Clean monospace style reserved exclusively for SKUs and Bin/Shelf locations.
  static TextStyle mono({
    double fontSize = 11.5,
    FontWeight fontWeight = FontWeight.w500,
    Color color = AppColors.textSecondary,
    double letterSpacing = 0.2,
  }) {
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['SFMono-Regular', 'Menlo', 'Roboto Mono', 'Consolas'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      fontFeatures: tabularFeatures,
    );
  }

  /// Applies tabular numerals to any base style for aligned counts, thresholds, and percentages.
  static TextStyle tabular({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      fontFeatures: tabularFeatures,
    );
  }

  /// Formats stored locations like "Bin A1 • Shelf 1" into compact "Bin A1·S1" for display.
  static String formatLocation(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed
        .replaceAll(RegExp(r'\s*[•·]\s*Shelf\s*', caseSensitive: false), '·S')
        .replaceAll(RegExp(r'\s*•\s*'), '·')
        .replaceAll(RegExp(r'\s*·\s*'), '·');
  }

  /// Clean singular/plural unit label.
  static String units(int count) => count == 1 ? '1 unit' : '$count units';
}
