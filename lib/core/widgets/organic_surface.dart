import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';

/// Deterministic softly-sculpted organic rounded shape used for Vault racks,
/// Project cards, Asset Credits cards, and the Component Details hero backdrop.
///
/// The subtle asymmetry is seeded by [variant] so shapes never flicker or
/// randomize on widget rebuilds.
class OrganicSurface extends StatelessWidget {
  final Widget child;
  final int variant;
  final Color color;
  final Color? borderColor;
  final double borderWidth;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double waveAmplitude;
  final double cornerRadius;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const OrganicSurface({
    super.key,
    required this.child,
    this.variant = 0,
    this.color = ObsidianColors.surfacePrimary,
    this.borderColor,
    this.borderWidth = 1.0,
    this.padding,
    this.margin,
    this.waveAmplitude = 6.0,
    this.cornerRadius = 28.0,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final shape = _OrganicShapeBorder(
      variant: variant,
      amplitude: waveAmplitude,
      cornerRadius: cornerRadius,
      side: borderColor != null
          ? BorderSide(color: borderColor!, width: borderWidth)
          : BorderSide.none,
    );

    Widget content = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: child,
    );

    if (onTap != null || onLongPress != null) {
      content = Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          onLongPress: onLongPress,
          splashColor: ObsidianColors.sand.withValues(alpha: 0.08),
          highlightColor: ObsidianColors.sand.withValues(alpha: 0.04),
          child: content,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: ShapeDecoration(
        color: color,
        shape: shape,
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: content,
      ),
    );
  }
}

class _OrganicShapeBorder extends OutlinedBorder {
  final int variant;
  final double amplitude;
  final double cornerRadius;

  const _OrganicShapeBorder({
    required this.variant,
    required this.amplitude,
    required this.cornerRadius,
    super.side,
  });

  Path _buildPath(Rect rect) {
    final w = rect.width;
    final h = rect.height;
    final l = rect.left;
    final t = rect.top;
    final r = rect.right;
    final b = rect.bottom;
    final cr = math.min(cornerRadius, math.min(w, h) * 0.34);
    final a = math.min(amplitude, math.min(w, h) * 0.06);

    final phase = (variant % 7) * 0.92;
    double wv(double f) => math.sin(phase + f) * a;

    final path = Path()
      // Top edge
      ..moveTo(l + cr, t + wv(0.2) * 0.4)
      ..cubicTo(
        l + w * 0.35,
        t + wv(1.1) * 0.8,
        l + w * 0.68,
        t - wv(2.0) * 0.8,
        r - cr,
        t + wv(2.8) * 0.35,
      )
      // Top-right corner
      ..quadraticBezierTo(r, t + wv(3.1) * 0.25, r + wv(3.6) * 0.3, t + cr)
      // Right edge
      ..cubicTo(
        r + wv(4.1) * 0.8,
        t + h * 0.36,
        r - wv(5.0) * 0.8,
        t + h * 0.68,
        r + wv(5.8) * 0.35,
        b - cr,
      )
      // Bottom-right corner
      ..quadraticBezierTo(r, b, r - cr, b + wv(6.2) * 0.3)
      // Bottom edge
      ..cubicTo(
        l + w * 0.65,
        b + wv(6.9) * 0.8,
        l + w * 0.32,
        b - wv(7.7) * 0.8,
        l + cr,
        b + wv(8.4) * 0.35,
      )
      // Bottom-left corner
      ..quadraticBezierTo(l, b, l + wv(9.0) * 0.3, b - cr)
      // Left edge
      ..cubicTo(
        l - wv(9.8) * 0.8,
        t + h * 0.64,
        l + wv(10.5) * 0.8,
        t + h * 0.34,
        l + wv(11.1) * 0.35,
        t + cr,
      )
      // Top-left corner
      ..quadraticBezierTo(l, t, l + cr, t + wv(0.2) * 0.4)
      ..close();

    return path;
  }

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      _buildPath(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      _buildPath(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width <= 0) return;
    canvas.drawPath(_buildPath(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => _OrganicShapeBorder(
        variant: variant,
        amplitude: amplitude * t,
        cornerRadius: cornerRadius * t,
        side: side.scale(t),
      );

  @override
  OutlinedBorder copyWith({BorderSide? side}) => _OrganicShapeBorder(
        variant: variant,
        amplitude: amplitude,
        cornerRadius: cornerRadius,
        side: side ?? this.side,
      );
}

/// Torn-edge dark paper card with a strip of warm masking tape, used for the
/// individual Illustration Credits card on Component Details.
class TapedPaperCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  const TapedPaperCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 22, 16, 18),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: onTap,
          child: CustomPaint(
            painter: _TornPaperPainter(),
            child: Padding(
              padding: padding,
              child: child,
            ),
          ),
        ),
        Positioned(
          left: 14,
          top: -7,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: -0.44,
              child: Container(
                width: 66,
                height: 20,
                decoration: BoxDecoration(
                  color: ObsidianColors.tape.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TornPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()..moveTo(8, 2);

    // Slightly torn top edge
    const stepsX = 24;
    for (var i = 1; i <= stepsX; i++) {
      final x = 8 + (w - 16) * (i / stepsX);
      final jitter = math.sin(i * 1.9) * 2.2 + math.cos(i * 3.7) * 1.2;
      path.lineTo(x, 2 + jitter);
    }
    // Right edge
    for (var i = 1; i <= 8; i++) {
      final y = 2 + (h - 6) * (i / 8);
      path.lineTo(w - 2 + math.sin(i * 2.3) * 1.8, y);
    }
    // Bottom edge
    for (var i = stepsX; i >= 0; i--) {
      final x = 8 + (w - 16) * (i / stepsX);
      final jitter = math.cos(i * 2.1) * 2.2 + math.sin(i * 4.3) * 1.2;
      path.lineTo(x, h - 2 + jitter);
    }
    // Left edge
    for (var i = 8; i >= 0; i--) {
      final y = 2 + (h - 6) * (i / 8);
      path.lineTo(2 + math.cos(i * 2.9) * 1.8, y);
    }
    path.close();

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.45), 6, false);
    canvas.drawPath(path, Paint()..color = ObsidianColors.tornPaper);
    canvas.drawPath(
      path,
      Paint()
        ..color = ObsidianColors.outline.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Standard rounded charcoal card with subtle hairline border (level 1 shape).
class StudioCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const StudioCard({
    super.key,
    required this.child,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.all(14),
    this.margin,
    this.color,
    this.borderColor,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final bg = color ?? ObsidianColors.surfacePrimary;
    final stroke = borderColor ?? ObsidianColors.outlineSubtle;

    Widget content = Padding(
      padding: padding ?? EdgeInsets.zero,
      child: child,
    );

    if (onTap != null || onLongPress != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          onLongPress: onLongPress,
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
        border: Border.all(color: stroke, width: 1),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: content,
      ),
    );
  }
}
