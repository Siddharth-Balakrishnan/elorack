import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import 'studio_doodles.dart';

/// Shared Obsidian Studio warm-dark background with faint dot grid and
/// restrained warm ambient depth.
class StudioBackground extends StatelessWidget {
  final Widget child;
  final bool showDotGrid;
  final double dotSpacing;

  const StudioBackground({
    super.key,
    required this.child,
    this.showDotGrid = true,
    this.dotSpacing = 22,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ObsidianColors.canvasTop,
            ObsidianColors.canvas,
            ObsidianColors.canvasBottom,
          ],
          stops: [0.0, 0.45, 1.0],
        ),
      ),
      child: showDotGrid
          ? Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: DotGridPainter(
                        spacing: dotSpacing,
                        dotRadius: 0.9,
                        color: ObsidianColors.dotGrid.withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                ),
                child,
              ],
            )
          : child,
    );
  }
}
