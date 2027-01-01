import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_typography.dart';

/// Original EloRack dual-peak rack logo mark seen across all references.
class EloRackLogoMark extends StatelessWidget {
  final double size;
  final Color color;

  const EloRackLogoMark({
    super.key,
    this.size = 24,
    this.color = ObsidianColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 1.25, size * 0.78),
      painter: _LogoMarkPainter(color: color),
    );
  }
}

class _LogoMarkPainter extends CustomPainter {
  final Color color;

  const _LogoMarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Two soft rounded triangular/trapezoidal rack peaks side-by-side
    final left = Path()
      ..moveTo(w * 0.04, h * 0.88)
      ..quadraticBezierTo(w * 0.01, h * 0.98, w * 0.12, h * 0.98)
      ..lineTo(w * 0.45, h * 0.98)
      ..quadraticBezierTo(w * 0.54, h * 0.98, w * 0.50, h * 0.84)
      ..lineTo(w * 0.34, h * 0.14)
      ..quadraticBezierTo(w * 0.28, h * 0.0, w * 0.21, h * 0.14)
      ..close();

    final right = Path()
      ..moveTo(w * 0.50, h * 0.84)
      ..quadraticBezierTo(w * 0.47, h * 0.98, w * 0.56, h * 0.98)
      ..lineTo(w * 0.88, h * 0.98)
      ..quadraticBezierTo(w * 0.99, h * 0.98, w * 0.95, h * 0.84)
      ..lineTo(w * 0.78, h * 0.14)
      ..quadraticBezierTo(w * 0.72, h * 0.0, w * 0.65, h * 0.14)
      ..close();

    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
  }

  @override
  bool shouldRepaint(covariant _LogoMarkPainter old) => old.color != color;
}

/// Diagonal green accent hatch strokes shown in header bars of secondary tabs.
class HeaderHatchStrokes extends StatelessWidget {
  final int count;
  final double height;
  final Color color;

  const HeaderHatchStrokes({
    super.key,
    this.count = 4,
    this.height = 12,
    this.color = ObsidianColors.hatchGreen,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(count * 11.0, height),
      painter: _HatchPainter(count: count, color: color),
    );
  }
}

class _HatchPainter extends CustomPainter {
  final int count;
  final Color color;

  const _HatchPainter({required this.count, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.72)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final x = i * 10.5 + 2;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + 7.5, 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HatchPainter old) =>
      old.count != count || old.color != color;
}

/// Tiny hand-drawn smiling microchip doodle used sparingly across the workbench.
class SmilingChipDoodle extends StatelessWidget {
  final double size;
  final double rotation;
  final Color color;
  final bool showRays;

  const SmilingChipDoodle({
    super.key,
    this.size = 56,
    this.rotation = 0.24,
    this.color = ObsidianColors.doodleCream,
    this.showRays = true,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: rotation,
          child: CustomPaint(
            size: Size(size, size),
            painter: _SmilingChipPainter(color: color, showRays: showRays),
          ),
        ),
      ),
    );
  }
}

class _SmilingChipPainter extends CustomPainter {
  final Color color;
  final bool showRays;

  const _SmilingChipPainter({required this.color, required this.showRays});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = color.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.032
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(s * 0.48, s * 0.54),
        width: s * 0.46,
        height: s * 0.44,
      ),
      Radius.circular(s * 0.055),
    );
    canvas.drawRRect(bodyRect, stroke);

    // Inner die outline
    final dieRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(s * 0.48, s * 0.54),
        width: s * 0.34,
        height: s * 0.32,
      ),
      Radius.circular(s * 0.03),
    );
    canvas.drawRRect(dieRect, stroke..strokeWidth = s * 0.02);

    // Pins on all 4 sides
    stroke.strokeWidth = s * 0.028;
    const pinCount = 4;
    for (var i = 0; i < pinCount; i++) {
      final frac = (i + 0.5) / pinCount;
      final px = s * 0.25 + frac * s * 0.46;
      final py = s * 0.32 + frac * s * 0.44;
      // Top & bottom
      canvas.drawLine(Offset(px, s * 0.32), Offset(px, s * 0.21), stroke);
      canvas.drawLine(Offset(px, s * 0.76), Offset(px, s * 0.87), stroke);
      // Left & right
      canvas.drawLine(Offset(s * 0.25, py), Offset(s * 0.14, py), stroke);
      canvas.drawLine(Offset(s * 0.71, py), Offset(s * 0.82, py), stroke);
    }

    // Smiling face
    final fill = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(s * 0.41, s * 0.50), s * 0.024, fill);
    canvas.drawCircle(Offset(s * 0.55, s * 0.50), s * 0.024, fill);

    final smile = Path()
      ..moveTo(s * 0.39, s * 0.57)
      ..quadraticBezierTo(s * 0.48, s * 0.65, s * 0.57, s * 0.56);
    canvas.drawPath(smile, stroke..strokeWidth = s * 0.028);

    // Playful spark rays
    if (showRays) {
      final rayPaint = Paint()
        ..color = ObsidianColors.sand.withValues(alpha: 0.62)
        ..strokeWidth = s * 0.026
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(s * 0.76, s * 0.22), Offset(s * 0.86, s * 0.11), rayPaint);
      canvas.drawLine(Offset(s * 0.83, s * 0.30), Offset(s * 0.95, s * 0.24), rayPaint);
      canvas.drawLine(Offset(s * 0.66, s * 0.16), Offset(s * 0.70, s * 0.05), rayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SmilingChipPainter old) =>
      old.color != color || old.showRays != showRays;
}

/// Three tiny diagonal maker spark strokes used near stickers and illustrations.
class SparkStrokes extends StatelessWidget {
  final double size;
  final Color color;
  final double rotation;

  const SparkStrokes({
    super.key,
    this.size = 24,
    this.color = ObsidianColors.sand,
    this.rotation = 0,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: rotation,
          child: CustomPaint(
            size: Size(size, size),
            painter: _SparkPainter(color: color),
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final Color color;

  const _SparkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.12, size.height * 0.50),
      Offset(size.width * 0.38, size.height * 0.16),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.28, size.height * 0.72),
      Offset(size.width * 0.72, size.height * 0.30),
      p,
    );
    canvas.drawLine(
      Offset(size.width * 0.45, size.height * 0.86),
      Offset(size.width * 0.90, size.height * 0.64),
      p,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.color != color;
}

/// Faint organic coffee-ring stain placed subtly near the bottom corners.
class CoffeeRingMark extends StatelessWidget {
  final double size;
  final double opacity;

  const CoffeeRingMark({
    super.key,
    this.size = 86,
    this.opacity = 0.42,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: CustomPaint(
            size: Size(size, size),
            painter: _CoffeeRingPainter(),
          ),
        ),
      ),
    );
  }
}

class _CoffeeRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.42;

    final outer = Paint()
      ..color = ObsidianColors.coffeeRing.withValues(alpha: 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.036;

    final inner = Paint()
      ..color = const Color(0xFF9C7448).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.015;

    final path = Path();
    const steps = 48;
    for (var i = 0; i <= steps; i++) {
      final a = (i / steps) * math.pi * 2;
      final wobble = 1.0 + 0.045 * math.sin(a * 3 + 0.8) + 0.025 * math.cos(a * 5);
      final pt = Offset(cx + math.cos(a) * r * wobble, cy + math.sin(a) * r * wobble);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, outer);
    canvas.drawCircle(Offset(cx + 1.5, cy - 1), r * 0.94, inner);

    // Tiny coffee droplet specks
    final speck = Paint()..color = ObsidianColors.coffeeRing.withValues(alpha: 0.65);
    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.78), 1.8, speck);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.90), 1.1, speck);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Subtle handwritten maker Easter egg ("0 magic smoke ♡" etc.)
class MakerEasterEggText extends StatelessWidget {
  final String text;
  final double rotation;
  final double fontSize;
  final bool underline;

  const MakerEasterEggText({
    super.key,
    this.text = '0 magic smoke ♡',
    this.rotation = -0.07,
    this.fontSize = 19,
    this.underline = true,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: rotation,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                style: ObsidianTypography.hand(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w500,
                  color: ObsidianColors.doodleCream.withValues(alpha: 0.72),
                  height: 0.98,
                ),
              ),
              if (underline) ...[
                const SizedBox(height: 1),
                CustomPaint(
                  size: Size(text.length * fontSize * 0.28, 4),
                  painter: _WavyUnderlinePainter(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WavyUnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ObsidianColors.doodleCream.withValues(alpha: 0.42)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(0, size.height * 0.7)
      ..quadraticBezierTo(
        size.width * 0.5,
        0,
        size.width,
        size.height * 0.4,
      );
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Subtle PCB/schematic doodle shown on Settings Asset Library & Credits rows.
class MiniSchematicDoodle extends StatelessWidget {
  final double width;
  final double height;

  const MiniSchematicDoodle({
    super.key,
    this.width = 72,
    this.height = 38,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size(width, height),
          painter: _SchematicDoodlePainter(),
        ),
      ),
    );
  }
}

class _SchematicDoodlePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ObsidianColors.sand.withValues(alpha: 0.36)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final rect = Rect.fromLTWH(4, 6, size.width - 8, size.height - 12);
    canvas.drawRect(rect, p);
    for (var x = 14.0; x < rect.right; x += 10) {
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), p..color = ObsidianColors.sand.withValues(alpha: 0.14));
    }
    for (var y = 14.0; y < rect.bottom; y += 9) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), p);
    }

    // Tiny resistor symbol
    final rPaint = Paint()
      ..color = ObsidianColors.doodleCream.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final midY = size.height * 0.5;
    canvas.drawLine(Offset(12, midY), Offset(22, midY), rPaint);
    canvas.drawRect(Rect.fromCenter(center: Offset(36, midY), width: 28, height: 10), rPaint);
    canvas.drawLine(Offset(50, midY), Offset(size.width - 12, midY), rPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Low-opacity spatial dot grid painter used across canvas & screens.
class DotGridPainter extends CustomPainter {
  final double spacing;
  final double dotRadius;
  final Offset offset;
  final Color color;

  const DotGridPainter({
    this.spacing = 24,
    this.dotRadius = 1.05,
    this.offset = Offset.zero,
    this.color = const Color(0x3D524A40),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final startX = (offset.dx % spacing) - spacing;
    final startY = (offset.dy % spacing) - spacing;

    for (var y = startY; y <= size.height + spacing; y += spacing) {
      for (var x = startX; x <= size.width + spacing; x += spacing) {
        canvas.drawCircle(Offset(x, y), dotRadius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant DotGridPainter old) =>
      old.spacing != spacing ||
      old.dotRadius != dotRadius ||
      old.offset != offset ||
      old.color != color;
}
