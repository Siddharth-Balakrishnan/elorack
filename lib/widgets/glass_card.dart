import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Clean white instrument surface card with a crisp 1px `#E6E9EF` hairline border
/// and flat elevation (no heavy drop shadows or blur passes).
class GlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? fillColor;
  final Color? borderColor;
  final VoidCallback? onTap;
  final double borderWidth;
  final List<BoxShadow>? customShadow;

  const GlassCard({
    super.key,
    required this.child,
    this.borderRadius = 16.0,
    this.padding = const EdgeInsets.all(16.0),
    this.margin,
    this.fillColor,
    this.borderColor,
    this.onTap,
    this.borderWidth = 1.0,
    this.customShadow,
  });

  const GlassCard.tile({
    super.key,
    required this.child,
    this.borderRadius = 12.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
    this.margin,
    this.fillColor,
    this.borderColor,
    this.onTap,
    this.borderWidth = 1.0,
    this.customShadow,
  });

  const GlassCard.pill({
    super.key,
    required this.child,
    this.borderRadius = 999.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 12.0, vertical: 7.0),
    this.margin,
    this.fillColor,
    this.borderColor,
    this.onTap,
    this.borderWidth = 1.0,
    this.customShadow,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final bg = fillColor ?? AppColors.surface;
    final stroke = borderColor ?? AppColors.border;

    Widget content = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: child,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          splashColor: AppColors.primary.withValues(alpha: 0.06),
          highlightColor: AppColors.primary.withValues(alpha: 0.03),
          child: content,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: stroke, width: borderWidth),
        boxShadow: customShadow,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: content,
      ),
    );
  }
}
