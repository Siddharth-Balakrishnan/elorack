import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../models/workbench_layout.dart';
import 'workbench_geometry.dart';

/// Paints graceful Bézier splines for:
/// 1. Live component-to-project allocation relationships (muted sage)
/// 2. Workbench annotation attachment curves (warm cream / sand)
class WorkbenchConnectionPainter extends CustomPainter {
  final List<AllocationEdge> edges;
  final List<WorkbenchAnnotation> annotations;
  final Map<String, Rect> componentRects;
  final Map<String, Rect> rackRects;
  final Map<String, Rect> projectRects;
  final bool showProjectConnections;
  final String? selectedComponentId;
  final String? selectedProjectId;
  final double zoomScale;

  const WorkbenchConnectionPainter({
    required this.edges,
    required this.annotations,
    required this.componentRects,
    required this.rackRects,
    required this.projectRects,
    required this.showProjectConnections,
    this.selectedComponentId,
    this.selectedProjectId,
    this.zoomScale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final hasSelection =
        selectedComponentId != null || selectedProjectId != null;

    // 1. Project allocation curves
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

        final (start, end, c1, c2) =
            _computeSpline(edge.sourceRect, edge.targetRect);

        final path = Path()
          ..moveTo(start.dx, start.dy)
          ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);

        final stroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = isEmphasized ? 2.2 : 1.35
          ..strokeCap = StrokeCap.round;

        canvas.drawPath(path, stroke);

        // Anchor ports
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

        // Show exact allocation quantity badge on emphasized edge or high zoom
        if (isEmphasized || (zoomScale >= 1.18 && !hasSelection)) {
          final mid = _cubicPoint(start, c1, c2, end, 0.5);
          _drawQtyBadge(canvas, mid, '×${edge.quantity}', isEmphasized);
        }
      }
    }

    // 2. Annotation attachment lines (warm sand/cream)
    for (final note in annotations) {
      if (note.attachedId == null ||
          note.attachedType == AnnotationAttachmentType.none) {
        continue;
      }

      Rect? target;
      if (note.attachedType == AnnotationAttachmentType.component) {
        target = componentRects[note.attachedId!];
      } else if (note.attachedType == AnnotationAttachmentType.rack) {
        target = rackRects[note.attachedId!];
      } else if (note.attachedType == AnnotationAttachmentType.project) {
        target = projectRects[note.attachedId!];
      }
      if (target == null) continue;

      // Skip long line if sticker sits directly on top of its component
      final noteCenter = Offset(note.x + 52, note.y + 28);
      final dist = (noteCenter - target.center).distance;
      if (dist < 115 && note.type == AnnotationType.warningSticker) {
        continue;
      }

      final start = _nearestEdgePoint(target, noteCenter);
      final end = _nearestEdgePoint(
        Rect.fromLTWH(note.x, note.y, 108, 60),
        start,
      );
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

      // Anchor dot on target
      canvas.drawCircle(
        start,
        3.5,
        Paint()..color = color,
      );

      // Subtle arrowhead pointing to target for testedBadge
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
  }

  (Offset, Offset, Offset, Offset) _computeSpline(Rect src, Rect dst) {
    final sCenter = src.center;
    final dCenter = dst.center;

    final Offset start;
    final Offset end;
    final dx = dCenter.dx - sCenter.dx;
    final dy = dCenter.dy - sCenter.dy;

    if (dx.abs() > 140) {
      if (dx > 0) {
        start = Offset(src.right - 2, src.center.dy);
        end = Offset(dst.left, dst.center.dy);
      } else {
        start = Offset(src.left + 2, src.center.dy);
        end = Offset(dst.right, dst.center.dy);
      }
      final midX = (start.dx + end.dx) * 0.5;
      return (start, end, Offset(midX, start.dy), Offset(midX, end.dy));
    } else {
      if (dy > 0) {
        start = Offset(src.center.dx + 46, src.bottom - 10);
        end = Offset(dst.center.dx + 24, dst.top);
      } else {
        start = Offset(src.center.dx + 46, src.top + 10);
        end = Offset(dst.center.dx + 24, dst.bottom);
      }
      final midY = (start.dy + end.dy) * 0.5;
      return (start, end, Offset(start.dx, midY), Offset(end.dx, midY));
    }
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
