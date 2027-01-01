import 'package:flutter/material.dart';
import 'obsidian_colors.dart';

/// Shared spacing, radius, and sizing tokens for Obsidian Studio.
class ObsidianTokens {
  ObsidianTokens._();

  // Spacing scale: 4, 8, 12, 16, 20, 24, 32, 40
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;

  // Radii
  static const double rControl = 14;
  static const double rInput = 14;
  static const double rCard = 18;
  static const double rDock = 28;
  static const double rPill = 999;

  // Layout
  static const double pagePaddingH = 18;
  static const double dockHeight = 68;
  static const double dockBottomMargin = 12;
  static const double dockClearance = 104;
  static const double dotGridSpacing = 22;

  // Common subtle borders
  static Border hairline([Color color = ObsidianColors.outline]) =>
      Border.all(color: color, width: 1);
}
