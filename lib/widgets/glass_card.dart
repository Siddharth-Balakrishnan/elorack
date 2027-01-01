import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';

/// Dark warm-charcoal Obsidian Studio surface card with subtle hairline border.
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
    this.borderRadius = 18.0,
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
    this.borderRadius = 14.0,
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
    final bg = fillColor ?? ObsidianColors.surfacePrimary;
    final stroke = borderColor ?? ObsidianColors.outline;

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
          splashColor: ObsidianColors.sand.withValues(alpha: 0.08),
          highlightColor: ObsidianColors.sand.withValues(alpha: 0.04),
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
