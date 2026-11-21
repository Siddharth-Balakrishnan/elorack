import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Canvas & Background
  static const Color background = Color(0xFFF3F7FC);
  static const Color orbTopLeft = Color(0xFFCFE4FF);
  static const Color orbMidRight = Color(0xFFDDF3FF);
  static const Color orbBottomLeft = Color(0xFFE4E7FF);

  // Glass tokens
  static final Color glassFill = Colors.white.withValues(alpha: 0.72);
  static final Color glassBorder = Colors.white.withValues(alpha: 0.90);
  static final Color glassCardShadow = const Color(0xFF0F172A).withValues(alpha: 0.05);

  // Brand Accent
  static const Color primary = Color(0xFF1472E6); // Electric Cobalt
  static const Color primaryDark = Color(0xFF0D54AC);
  static const Color primaryLight = Color(0xFFE6F0FD);

  // Text colors
  static const Color textPrimary = Color(0xFF0F172A); // Deep Slate
  static const Color textSecondary = Color(0xFF64748B); // Cool Gray
  static const Color textTertiary = Color(0xFF94A3B8);

  // Semantic status colors
  static const Color success = Color(0xFF10B981); // Emerald
  static const Color successBadge = Color(0xFFECFDF5);
  static const Color successDark = Color(0xFF065F46);

  static const Color warning = Color(0xFFF59E0B); // Amber
  static const Color warningBadge = Color(0xFFFFFBEB);
  static const Color warningDark = Color(0xFF92400E);

  static const Color danger = Color(0xFFEF4444); // Crimson
  static const Color dangerBadge = Color(0xFFFEF2F2);
  static const Color dangerDark = Color(0xFF991B1B);

  // Category Accent Colors
  static const Color catMicrocontroller = Color(0xFF3B82F6);
  static const Color catSensor = Color(0xFF10B981);
  static const Color catActuator = Color(0xFF8B5CF6);
  static const Color catCommunication = Color(0xFF06B6D4);
  static const Color catPower = Color(0xFFF59E0B);
  static const Color catDisplay = Color(0xFFEC4899);
  static const Color catPassives = Color(0xFF64748B);
  static const Color catMisc = Color(0xFF6366F1);
}

