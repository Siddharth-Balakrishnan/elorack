import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';

/// Legacy token bridge delegating directly to [ObsidianColors] so no screen
/// or shared widget can regress to the former light palette.
class AppColors {
  AppColors._();

  static const Color background = ObsidianColors.canvas;
  static const Color surface = ObsidianColors.surfacePrimary;
  static const Color surfaceMuted = ObsidianColors.surfaceSecondary;
  static const Color border = ObsidianColors.outline;
  static const Color borderSubtle = ObsidianColors.outlineSubtle;

  static const Color glassFill = ObsidianColors.surfacePrimary;
  static const Color glassBorder = ObsidianColors.outline;
  static final Color glassCardShadow = Colors.black.withValues(alpha: 0.35);

  static const Color primary = ObsidianColors.sage;
  static const Color primaryDark = ObsidianColors.sageFill;
  static const Color primaryLight = ObsidianColors.sageTint;

  static const Color textPrimary = ObsidianColors.textPrimary;
  static const Color textSecondary = ObsidianColors.textSecondary;
  static const Color textSubtitle = ObsidianColors.textMuted;
  static const Color textTertiary = ObsidianColors.textMuted;

  static const Color trackInactive = ObsidianColors.surfaceElevated;

  static const Color success = ObsidianColors.sage;
  static const Color successBadge = ObsidianColors.sageTint;
  static const Color successDark = ObsidianColors.sageBright;

  static const Color warning = ObsidianColors.amber;
  static const Color warningBadge = ObsidianColors.amberTint;
  static const Color warningDark = ObsidianColors.amber;

  static const Color danger = ObsidianColors.coral;
  static const Color dangerBadge = ObsidianColors.coralTint;
  static const Color dangerDark = ObsidianColors.coral;

  static const Color catMicrocontroller = ObsidianColors.catMicrocontroller;
  static const Color catSensor = ObsidianColors.catSensor;
  static const Color catActuator = ObsidianColors.catActuator;
  static const Color catCommunication = ObsidianColors.catCommunication;
  static const Color catPower = ObsidianColors.catPower;
  static const Color catDisplay = ObsidianColors.catDisplay;
  static const Color catPassives = ObsidianColors.catPassives;
  static const Color catMisc = ObsidianColors.catMisc;
}
