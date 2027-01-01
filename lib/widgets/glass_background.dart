import 'package:flutter/material.dart';
import '../core/widgets/studio_background.dart';

/// Delegates to [StudioBackground] (Obsidian Studio warm-dark dot-grid canvas).
class GlassBackground extends StatelessWidget {
  final Widget child;
  final bool showDotGrid;

  const GlassBackground({
    super.key,
    required this.child,
    this.showDotGrid = true,
  });

  @override
  Widget build(BuildContext context) {
    return StudioBackground(
      showDotGrid: showDotGrid,
      child: child,
    );
  }
}
