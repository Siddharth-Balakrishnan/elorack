import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';

/// Fixed screen-space interactive minimap synchronized live with the Vault canvas.
/// Tap or drag inside the minimap to pan the main canvas viewport; tap the
/// expand icon to fit the whole workspace to view.
class WorkbenchMinimap extends StatelessWidget {
  final Offset worldOrigin;
  final Size worldSize;
  final Rect viewportInWorld;
  final Map<String, Rect> rackRects;
  final Map<String, Rect> projectRects;
  final ValueChanged<Offset> onPanToWorldCenter;
  final VoidCallback onFitToView;

  static const double width = 108;
  static const double height = 74;

  const WorkbenchMinimap({
    super.key,
    this.worldOrigin = Offset.zero,
    required this.worldSize,
    required this.viewportInWorld,
    required this.rackRects,
    required this.projectRects,
    required this.onPanToWorldCenter,
    required this.onFitToView,
  });

  (Offset, Size) _contentBounds() {
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final r in [...rackRects.values, ...projectRects.values]) {
      minX = math.min(minX, r.left);
      minY = math.min(minY, r.top);
      maxX = math.max(maxX, r.right);
      maxY = math.max(maxY, r.bottom);
    }
    if (!minX.isFinite) return (worldOrigin, worldSize);
    const pad = 60.0;
    return (
      Offset(minX - pad, minY - pad),
      Size((maxX - minX) + pad * 2, (maxY - minY) + pad * 2),
    );
  }

  void _handleTouch(Offset localPos) {
    final (origin, size) = _contentBounds();
    final scale = math.min(
      (width - 12) / size.width,
      (height - 12) / size.height,
    );
    final drawW = size.width * scale;
    final drawH = size.height * scale;
    final ox = (width - drawW) / 2;
    final oy = (height - drawH) / 2;

    final lx = ((localPos.dx - ox) / scale).clamp(0.0, size.width);
    final ly = ((localPos.dy - oy) / scale).clamp(0.0, size.height);
    onPanToWorldCenter(Offset(lx, ly) + origin);
  }

  @override
  Widget build(BuildContext context) {
    final (origin, size) = _contentBounds();
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ObsidianColors.outline, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.38),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _handleTouch(d.localPosition),
              onPanUpdate: (d) => _handleTouch(d.localPosition),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: CustomPaint(
                  painter: _MinimapPainter(
                    worldOrigin: origin,
                    worldSize: size,
                    viewportInWorld: viewportInWorld,
                    rackRects: rackRects,
                    projectRects: projectRects,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: Semantics(
              button: true,
              label: 'Fit workspace to view',
              child: InkWell(
                onTap: onFitToView,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceElevated.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.open_in_full_rounded,
                    size: 11,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  final Offset worldOrigin;
  final Size worldSize;
  final Rect viewportInWorld;
  final Map<String, Rect> rackRects;
  final Map<String, Rect> projectRects;

  const _MinimapPainter({
    this.worldOrigin = Offset.zero,
    required this.worldSize,
    required this.viewportInWorld,
    required this.rackRects,
    required this.projectRects,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      (size.width - 12) / worldSize.width,
      (size.height - 12) / worldSize.height,
    );
    final ox = (size.width - worldSize.width * scale) / 2;
    final oy = (size.height - worldSize.height * scale) / 2;

    Rect mapRect(Rect r) {
      final lr = r.shift(-worldOrigin);
      return Rect.fromLTWH(
        ox + lr.left * scale,
        oy + lr.top * scale,
        lr.width * scale,
        lr.height * scale,
      );
    }

    final rackColors = [
      const Color(0xFF475748),
      const Color(0xFF4D4A56),
      const Color(0xFF564B3A),
      const Color(0xFF3E4E52),
    ];

    var i = 0;
    for (final r in rackRects.values) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(mapRect(r), const Radius.circular(3)),
        Paint()..color = rackColors[i % rackColors.length].withValues(alpha: 0.72),
      );
      i++;
    }

    for (final p in projectRects.values) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(mapRect(p), const Radius.circular(2)),
        Paint()..color = ObsidianColors.sage.withValues(alpha: 0.65),
      );
    }

    // Current viewport indicator rectangle
    final vp = mapRect(viewportInWorld).intersect(Offset.zero & size);
    canvas.drawRRect(
      RRect.fromRectAndRadius(vp, const Radius.circular(2.5)),
      Paint()..color = ObsidianColors.textPrimary.withValues(alpha: 0.08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(vp, const Radius.circular(2.5)),
      Paint()
        ..color = ObsidianColors.textPrimary.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15,
    );
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) => true;
}
