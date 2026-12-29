import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Neutral daylight canvas wrapper (`#F7F8FA`) with no decorative gradient washes.
class GlassBackground extends StatelessWidget {
  final Widget child;

  const GlassBackground({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: child,
    );
  }
}
