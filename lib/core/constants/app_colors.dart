import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Canvas & Surfaces (Daylight Instrument)
  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F5F9);
  static const Color border = Color(0xFFE6E9EF);
  static const Color borderSubtle = Color(0xFFEEF1F6);

  // Kept for backwards compatibility across existing references
  static const Color glassFill = surface;
  static const Color glassBorder = border;
  static final Color glassCardShadow = const Color(0xFF0F172A).withValues(alpha: 0.06);

  // Brand Accent (Single Cobalt Blue)
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryDark = Color(0xFF1D4ED8);
  static const Color primaryLight = Color(0xFFEFF6FF);

  // Text Hierarchy
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color textSubtitle = Color(0xFF64748B);
  static const Color textTertiary = Color(0xFF94A3B8);

  // Switches / Controls
  static const Color trackInactive = Color(0xFFE2E8F0);

  // Semantic Status Tints
  static const Color success = Color(0xFF047857);
  static const Color successBadge = Color(0xFFECFDF5);
  static const Color successDark = Color(0xFF047857);

  static const Color warning = Color(0xFFB45309);
  static const Color warningBadge = Color(0xFFFFFBEB);
  static const Color warningDark = Color(0xFFB45309);

  static const Color danger = Color(0xFFB91C1C);
  static const Color dangerBadge = Color(0xFFFEF2F2);
  static const Color dangerDark = Color(0xFFB91C1C);

  // Restrained Category Accent Colors
  static const Color catMicrocontroller = Color(0xFF2563EB);
  static const Color catSensor = Color(0xFF047857);
  static const Color catActuator = Color(0xFF6D28D9);
  static const Color catCommunication = Color(0xFF0E7490);
  static const Color catPower = Color(0xFFB45309);
  static const Color catDisplay = Color(0xFFBE185D);
  static const Color catPassives = Color(0xFF475569);
  static const Color catMisc = Color(0xFF4338CA);
}
