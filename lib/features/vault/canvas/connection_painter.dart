import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../models/workbench_layout.dart';
import 'workbench_geometry.dart';
import 'workbench_layout_engine.dart';

/// Paints graceful, obstacle-aware Bézier splines for:
/// 1. Live component-to-project allocation relationships (muted sage)
/// 2. Workbench annotation attachment curves (warm cream / sand)
/// 3. Auto-derived procurement sticky-note attachment curves (warm sand)
///
/// Accepts [worldOrigin] so negative world coordinates (e.g. a node placed
/// left of Rack A) map seamlessly into the canvas Stack's local coordinate space.
class WorkbenchConnectionPainter extends CustomPainter {
  final List<AllocationEdge> edges;
  final List<WorkbenchAnnotation> annotations;
  final List<ProcurementStickySpec> procurementStickies;
  final Map<String, Rect> componentRects;
  final Map<String, Rect> rackRects;
  final Map<String, Rect> projectRects;
  final bool showProjectConnections;
  final String? selectedComponentId;
  final String? selectedProjectId;
  final double zoomScale;
  final Offset worldOrigin;

  const WorkbenchConnectionPainter({
    required this.edges,
    required this.annotations,
    this.procurementStickies = const [],
    required this.componentRects,
    required this.rackRects,
    required this.projectRects,
    required this.showProjectConnections,
    this.selectedComponentId,
    this.selectedProjectId,
    this.zoomScale = 1.0,
    this.worldOrigin = Offset.zero,
  });

  Rect _local(Rect r) => r.shift(-worldOrigin);

  @override
  void paint(Canvas canvas, Size size) {
    final hasSelection =
        selectedComponentId != null || selectedProjectId != null;

    // 1. Project allocation curves (routed cleanly around unrelated racks)
    if (showProjectConnections) {
      for (final edge in edges) {
        final isEmphasized = edge.componentId == selectedComponentId ||
            edge.projectId == selectedProjectId;

        final alpha = isEmphasized
            ? 0.92
            : hasSelection
                ? 0.14
                : zoomScale < 0.62
                    ? 0.30
                    : 0.58;

        final color = (isEmphasized
                ? ObsidianColors.sageBright
                : edge.isArchived
                    ? ObsidianColors.textMuted
                    : ObsidianColors.sage)
            .withValues(alpha: alpha);

        final src = _local(edge.sourceRect);
        final dst = _local(edge.targetRect);

        // Identify unrelated rack obstacles so lines detour through corridors
        final blockers = <Rect>[];
        for (final rr in rackRects.values) {
          final lr = _local(rr);
          if (!lr.overlaps(src.inflate(2)) && !lr.overlaps(dst.inflate(2))) {
            blockers.add(lr);
          }
        }

        final (start, end, path, midPoint) =
            _buildRoutedSpline(src, dst, blockers);

        final stroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = isEmphasized ? 2.2 : 1.35
          ..strokeCap = StrokeCap.round;

        canvas.drawPath(path, stroke);

        final portRadius = isEmphasized ? 4.2 : 3.2;
        canvas.drawCircle(
          start,
          portRadius,
          Paint()..color = ObsidianColors.canvas,
        );
        canvas.drawCircle(
          start,
          portRadius - 0.8,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(
          end,
          portRadius,
          Paint()..color = color,
        );

        if (isEmphasized || (zoomScale >= 1.18 && !hasSelection)) {
          _drawQtyBadge(canvas, midPoint, '×${edge.quantity}', isEmphasized);
        }
      }
    }

    // 2. Annotation attachment lines (warm sand/cream)
    for (final note in annotations) {
      if (note.attachedId == null ||
          note.attachedType == AnnotationAttachmentType.none) {
        continue;
      }

      Rect? targetWorld;
      if (note.attachedType == AnnotationAttachmentType.component) {
        targetWorld = componentRects[note.attachedId!];
      } else if (note.attachedType == AnnotationAttachmentType.rack) {
        targetWorld = rackRects[note.attachedId!];
      } else if (note.attachedType == AnnotationAttachmentType.project) {
        targetWorld = projectRects[note.attachedId!];
      }
      if (targetWorld == null) continue;

      final target = _local(targetWorld);
      final noteLocal = _local(Rect.fromLTWH(note.x, note.y, 108, 60));
      final noteCenter = noteLocal.center;
      final dist = (noteCenter - target.center).distance;
      if (dist < 115 && note.type == AnnotationType.warningSticker) {
        continue;
      }

      final start = _nearestEdgePoint(target, noteCenter);
      final end = _nearestEdgePoint(noteLocal, start);
      final ctrl = Offset(
        (start.dx + end.dx) / 2,
        start.dy + (end.dy - start.dy) * 0.25 + (dist > 140 ? 22 : -14),
      );

      final color = (note.type == AnnotationType.stickyNote
              ? ObsidianColors.sand
              : ObsidianColors.doodleCream)
          .withValues(alpha: 0.72);

      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);

      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round,
      );

      canvas.drawCircle(start, 3.5, Paint()..color = color);

      if (note.type == AnnotationType.testedBadge) {
        final angle = math.atan2(start.dy - ctrl.dy, start.dx - ctrl.dx);
        final a1 = Offset(
          start.dx - math.cos(angle - 0.5) * 8,
          start.dy - math.sin(angle - 0.5) * 8,
        );
        final a2 = Offset(
          start.dx - math.cos(angle + 0.5) * 8,
          start.dy - math.sin(angle + 0.5) * 8,
        );
        final arrow = Path()
          ..moveTo(a1.dx, a1.dy)
          ..lineTo(start.dx, start.dy)
          ..lineTo(a2.dx, a2.dy);
        canvas.drawPath(
          arrow,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // 3. Auto-derived procurement sticky note attachment splines (warm sand)
    for (final sticky in procurementStickies) {
      final targetWorld = componentRects[sticky.componentId];
      if (targetWorld == null) continue;
      final target = _local(targetWorld);
      final stickyRect = _local(sticky.rect);
      final start = _nearestEdgePoint(target, stickyRect.center);
      final end = _nearestEdgePoint(stickyRect, start);
      final midX = (start.dx + end.dx) * 0.5;
      final ctrl1 = Offset(midX, start.dy + 16);
      final ctrl2 = Offset(midX, end.dy - 12);

      final color = ObsidianColors.stickyYellow.withValues(alpha: 0.72);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(ctrl1.dx, ctrl1.dy, ctrl2.dx, ctrl2.dy, end.dx, end.dy);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(start, 3.4, Paint()..color = color);
    }
  }

  (Offset, Offset, Path, Offset) _buildRoutedSpline(
    Rect src,
    Rect dst,
    List<Rect> blockers,
  ) {
    final sCenter = src.center;
    final dCenter = dst.center;
    final dx = dCenter.dx - sCenter.dx;
    final dy = dCenter.dy - sCenter.dy;

    final Offset start;
    final Offset end;
    if (dx.abs() >= dy.abs() * 0.65 && dx.abs() > 80) {
      if (dx > 0) {
        start = Offset(src.right - 2, src.center.dy);
        end = Offset(dst.left, dst.center.dy);
      } else {
        start = Offset(src.left + 2, src.center.dy);
        end = Offset(dst.right, dst.center.dy);
      }
    } else {
      if (dy > 0) {
        start = Offset(src.center.dx, src.bottom - 2);
        end = Offset(dst.center.dx, dst.top);
      } else {
        start = Offset(src.center.dx, src.top + 2);
        end = Offset(dst.center.dx, dst.bottom);
      }
    }

    // Check if direct straight segment cuts through an unrelated rack
    Rect? hitBlocker;
    for (final b in blockers) {
      if (_segmentIntersectsRect(start, end, b.deflate(6))) {
        hitBlocker = b;
        break;
      }
    }

    if (hitBlocker == null) {
      final path = Path()..moveTo(start.dx, start.dy);
      if (dx.abs() >= dy.abs() * 0.65 && dx.abs() > 80) {
        final midX = (start.dx + end.dx) * 0.5;
        final c1 = Offset(midX, start.dy);
        final c2 = Offset(midX, end.dy);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
        return (start, end, path, _cubicPoint(start, c1, c2, end, 0.5));
      } else {
        final midY = (start.dy + end.dy) * 0.5;
        final c1 = Offset(start.dx, midY);
        final c2 = Offset(end.dx, midY);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
        return (start, end, path, _cubicPoint(start, c1, c2, end, 0.5));
      }
    }

    // Detour smoothly through the nearest horizontal or vertical corridor around hitBlocker
    final pad = 16.0;
    final candidates = [
      Offset((start.dx + end.dx) / 2, hitBlocker.top - pad),
      Offset((start.dx + end.dx) / 2, hitBlocker.bottom + pad),
      Offset(hitBlocker.left - pad, (start.dy + end.dy) / 2),
      Offset(hitBlocker.right + pad, (start.dy + end.dy) / 2),
    ];
    candidates.sort((a, b) =>
        ((a - start).distance + (end - a).distance)
            .compareTo((b - start).distance + (end - b).distance));
    final wp = candidates.first;

    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(wp.dx, wp.dy, end.dx, end.dy);
    final mid = Offset(
      0.25 * start.dx + 0.5 * wp.dx + 0.25 * end.dx,
      0.25 * start.dy + 0.5 * wp.dy + 0.25 * end.dy,
    );
    return (start, end, path, mid);
  }

  bool _segmentIntersectsRect(Offset a, Offset b, Rect r) {
    if (r.contains(a) || r.contains(b)) return true;
    return _segCross(a, b, r.topLeft, r.topRight) ||
        _segCross(a, b, r.topRight, r.bottomRight) ||
        _segCross(a, b, r.bottomRight, r.bottomLeft) ||
        _segCross(a, b, r.bottomLeft, r.topLeft);
  }

  bool _segCross(Offset a, Offset b, Offset c, Offset d) {
    double cr(Offset o, Offset p, Offset q) =>
        (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
    final d1 = cr(c, d, a);
    final d2 = cr(c, d, b);
    final d3 = cr(a, b, c);
    final d4 = cr(a, b, d);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  Offset _nearestEdgePoint(Rect rect, Offset target) {
    final cx = target.dx.clamp(rect.left, rect.right);
    final cy = target.dy.clamp(rect.top, rect.bottom);
    if ((cx - target.dx).abs() < 0.1 && (cy - target.dy).abs() < 0.1) {
      return rect.centerRight;
    }
    return Offset(cx, cy);
  }

  Offset _cubicPoint(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
    final mt = 1 - t;
    return p0 * (mt * mt * mt) +
        p1 * (3 * mt * mt * t) +
        p2 * (3 * mt * t * t) +
        p3 * (t * t * t);
  }

  void _drawQtyBadge(
    Canvas canvas,
    Offset center,
    String text,
    bool emphasized,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'JetBrainsMono',
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: emphasized ? ObsidianColors.textInverse : ObsidianColors.sage,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: tp.width + 10,
        height: tp.height + 5,
      ),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = emphasized
            ? ObsidianColors.sage
            : ObsidianColors.surfaceElevated,
    );
    canvas.drawRRect(
      rect,
      Paint()
        ..color = ObsidianColors.sageBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant WorkbenchConnectionPainter old) => true;
}
