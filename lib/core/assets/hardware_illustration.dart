import 'package:flutter/material.dart';
import '../../models/hardware_component.dart';
import '../theme/obsidian_colors.dart';
import 'hardware_asset_registry.dart';
import 'hardware_asset_resolver.dart';

/// Displays the resolved local hardware illustration (Tier 1 exact WebP,
/// Tier 2 family WebP, Tier 3 procedural PCB/module footprint, or Tier 4
/// category icon fallback) with zero rectangular image wells.
class HardwareIllustration extends StatelessWidget {
  final HardwareComponent? component;
  final String? assetIdOverride;
  final String? proceduralKindOverride;
  final ComponentCategory fallbackCategory;
  final double size;
  final BoxFit fit;

  const HardwareIllustration({
    super.key,
    required this.component,
    this.size = 76,
    this.fit = BoxFit.contain,
  })  : assetIdOverride = null,
        proceduralKindOverride = null,
        fallbackCategory = ComponentCategory.misc;

  const HardwareIllustration.byAssetId({
    super.key,
    required String assetId,
    this.size = 76,
    this.fit = BoxFit.contain,
    this.fallbackCategory = ComponentCategory.misc,
  })  : component = null,
        proceduralKindOverride = null,
        assetIdOverride = assetId;

  const HardwareIllustration.byProceduralKind({
    super.key,
    required String kind,
    this.size = 76,
    this.fit = BoxFit.contain,
    this.fallbackCategory = ComponentCategory.misc,
  })  : component = null,
        assetIdOverride = null,
        proceduralKindOverride = kind;

  @override
  Widget build(BuildContext context) {
    if (proceduralKindOverride != null) {
      return _ProceduralHardwareFootprint(
        kind: proceduralKindOverride!,
        size: size,
      );
    }

    final ResolvedHardwareAsset resolved;
    if (assetIdOverride != null) {
      final entry = HardwareAssetRegistry.instance.findById(assetIdOverride!);
      final src = entry != null
          ? (HardwareAssetRegistry.instance.findSourceById(entry.sourceId) ??
              HardwareAssetRegistry.instance.effectiveSources.first)
          : HardwareAssetRegistry.instance.effectiveSources.last;
      resolved = ResolvedHardwareAsset(
        entry: entry,
        tier: entry?.representationType ??
            AssetRepresentationType.categoryFallback,
        source: src,
      );
    } else if (component != null) {
      resolved = HardwareAssetResolver.resolve(component!);
    } else {
      return _buildCategoryFallback(fallbackCategory);
    }

    if (resolved.hasRasterAsset) {
      return SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          resolved.assetPath!,
          width: size,
          height: size,
          fit: fit,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) {
            return _ProceduralHardwareFootprint(
              kind: resolved.proceduralKind ?? 'mcu_board',
              size: size,
            );
          },
        ),
      );
    }

    if (resolved.tier == AssetRepresentationType.procedural) {
      return _ProceduralHardwareFootprint(
        kind: resolved.proceduralKind ?? 'dip_ic',
        size: size,
      );
    }

    return _buildCategoryFallback(component?.category ?? fallbackCategory);
  }

  Widget _buildCategoryFallback(ComponentCategory cat) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceElevated,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: ObsidianColors.outline, width: 1),
      ),
      child: Icon(cat.icon, size: size * 0.46, color: cat.color),
    );
  }
}

/// Tier 3 procedural hardware footprints painted natively in vector paths
/// for components without a raster render (including PN532 NFC red antenna PCB).
class _ProceduralHardwareFootprint extends StatelessWidget {
  final String kind;
  final double size;

  const _ProceduralHardwareFootprint({
    required this.kind,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FootprintPainter(kind: kind),
      ),
    );
  }
}

class _FootprintPainter extends CustomPainter {
  final String kind;

  const _FootprintPainter({required this.kind});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final cx = size.width / 2;
    final cy = size.height / 2;

    if (kind == 'pn532_nfc') {
      // Distinctive red PN532 V3 NFC PCB with white loop antenna traces
      final pcb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: s * 0.80, height: s * 0.72),
        Radius.circular(s * 0.08),
      );
      canvas.drawShadow(
        Path()..addRRect(pcb),
        Colors.black.withValues(alpha: 0.4),
        6,
        false,
      );
      canvas.drawRRect(pcb, Paint()..color = const Color(0xFFB3382E));
      canvas.drawRRect(
        pcb,
        Paint()
          ..color = const Color(0xFFDF6F63).withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );

      // White antenna loops
      final loopPaint = Paint()
        ..color = ObsidianColors.textPrimary.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.018;
      for (var i = 0; i < 3; i++) {
        final inset = s * (0.12 + i * 0.055);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx, cy - s * 0.04),
              width: s * 0.78 - inset,
              height: s * 0.62 - inset,
            ),
            Radius.circular(s * 0.04),
          ),
          loopPaint,
        );
      }

      // Centered black PN532 IC chip
      final chip = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.01), width: s * 0.22, height: s * 0.22),
        Radius.circular(s * 0.025),
      );
      canvas.drawRRect(chip, Paint()..color = const Color(0xFF1F1D1B));

      // Gold bottom header pins
      final pinPaint = Paint()..color = const Color(0xFFD6B266);
      for (var i = 0; i < 4; i++) {
        final px = cx - s * 0.18 + i * s * 0.12;
        canvas.drawCircle(Offset(px, cy + s * 0.28), s * 0.028, pinPaint);
      }
      return;
    }

    if (kind == 'arduino_uno' || kind == 'arduino_mega') {
      final isMega = kind == 'arduino_mega';
      final bw = isMega ? s * 0.90 : s * 0.78;
      final bh = s * 0.56;
      final pcb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh),
        Radius.circular(s * 0.06),
      );
      canvas.drawShadow(
        Path()..addRRect(pcb),
        Colors.black.withValues(alpha: 0.42),
        6,
        false,
      );
      canvas.drawRRect(pcb, Paint()..color = const Color(0xFF0E6C7A));
      canvas.drawRRect(
        pcb,
        Paint()
          ..color = const Color(0xFF4CA8B5).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      // Silver USB-B connector (top-left)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - bw / 2 - s * 0.04, cy - bh * 0.34, s * 0.18, s * 0.17),
          Radius.circular(s * 0.02),
        ),
        Paint()..color = const Color(0xFFB8BFC2),
      );
      // Black DC barrel jack (bottom-left)
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - bw / 2 - s * 0.02, cy + bh * 0.10, s * 0.16, s * 0.14),
          Radius.circular(s * 0.02),
        ),
        Paint()..color = const Color(0xFF1D1B1A),
      );
      // Header rails (top & bottom)
      final railPaint = Paint()..color = const Color(0xFF18191B);
      canvas.drawRect(
        Rect.fromLTWH(cx - bw * 0.24, cy - bh / 2 + s * 0.04, bw * 0.64, s * 0.06),
        railPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - bw * 0.24, cy + bh / 2 - s * 0.10, bw * 0.64, s * 0.06),
        railPaint,
      );
      if (isMega) {
        // Extra right-side double-row digital header unique to Mega 2560
        canvas.drawRect(
          Rect.fromLTWH(cx + bw / 2 - s * 0.10, cy - bh * 0.36, s * 0.07, bh * 0.72),
          railPaint,
        );
        // QFP ATmega2560 center IC
        final ic = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + s * 0.02, cy + s * 0.01), width: s * 0.18, height: s * 0.18),
          Radius.circular(s * 0.02),
        );
        canvas.drawRRect(ic, Paint()..color = const Color(0xFF1C1C1C));
      } else {
        // Classic DIP-28 ATmega328P horizontal IC unique to Uno R3
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx + s * 0.06, cy + s * 0.08), width: s * 0.34, height: s * 0.11),
            Radius.circular(s * 0.02),
          ),
          Paint()..color = const Color(0xFF1C1C1C),
        );
      }
      // White/red reset button + amber LED
      canvas.drawCircle(
        Offset(cx - bw * 0.10, cy - bh * 0.18),
        s * 0.036,
        Paint()..color = const Color(0xFFD96459),
      );
      canvas.drawCircle(
        Offset(cx + bw * 0.10, cy - bh * 0.15),
        s * 0.022,
        Paint()..color = ObsidianColors.ledGreen,
      );
      return;
    }

    if (kind == 'rpi_pico' || kind == 'rpi_pico_w') {
      final isW = kind == 'rpi_pico_w';
      final bw = s * 0.38;
      final bh = s * 0.84;
      final pcb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh),
        Radius.circular(s * 0.05),
      );
      canvas.drawShadow(
        Path()..addRRect(pcb),
        Colors.black.withValues(alpha: 0.42),
        6,
        false,
      );
      canvas.drawRRect(pcb, Paint()..color = const Color(0xFF1D6F42));
      // Castellated gold edge pads
      final padPaint = Paint()..color = const Color(0xFFD9BA6B);
      for (var i = 0; i < 10; i++) {
        final py = cy - bh * 0.40 + i * (bh * 0.80 / 9);
        canvas.drawCircle(Offset(cx - bw / 2 + s * 0.015, py), s * 0.018, padPaint);
        canvas.drawCircle(Offset(cx + bw / 2 - s * 0.015, py), s * 0.018, padPaint);
      }
      // Silver micro-USB at top
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - bh / 2 + s * 0.05), width: s * 0.14, height: s * 0.09),
          Radius.circular(s * 0.015),
        ),
        Paint()..color = const Color(0xFFC5CACD),
      );
      // White BOOTSEL button
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - bh * 0.22), width: s * 0.08, height: s * 0.06),
          Radius.circular(s * 0.012),
        ),
        Paint()..color = const Color(0xFFECEAE4),
      );
      // RP2040 chip
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.02), width: s * 0.13, height: s * 0.13),
        Paint()..color = const Color(0xFF1A1B1C),
      );
      // Pico W distinctive metal Wi-Fi shield on lower half
      if (isW) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + bh * 0.24), width: s * 0.24, height: s * 0.22),
            Radius.circular(s * 0.02),
          ),
          Paint()..color = const Color(0xFFC2C8CA),
        );
      }
      return;
    }

    if (kind == 'esp32_devkit') {
      final bw = s * 0.44;
      final bh = s * 0.80;
      final pcb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh),
        Radius.circular(s * 0.05),
      );
      canvas.drawRRect(pcb, Paint()..color = const Color(0xFF212121));
      canvas.drawRRect(
        pcb,
        Paint()
          ..color = const Color(0xFF55514B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1,
      );
      // Silver RF shield can at top
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - bh * 0.16), width: s * 0.28, height: s * 0.30),
          Radius.circular(s * 0.02),
        ),
        Paint()..color = const Color(0xFFB5B9BA),
      );
      // Micro-USB at bottom
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + bh / 2 - s * 0.04), width: s * 0.14, height: s * 0.08),
        Paint()..color = const Color(0xFFC7CACC),
      );
      return;
    }

    if (kind == 'oled_display') {
      final pcb = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: s * 0.78, height: s * 0.72),
        Radius.circular(s * 0.06),
      );
      canvas.drawShadow(
        Path()..addRRect(pcb),
        Colors.black.withValues(alpha: 0.45),
        6,
        false,
      );
      canvas.drawRRect(pcb, Paint()..color = const Color(0xFF1A3A6E));
      // 4 gold I2C header pads across top
      final pinPaint = Paint()..color = const Color(0xFFD9BA6B);
      for (var i = 0; i < 4; i++) {
        canvas.drawCircle(
          Offset(cx - s * 0.18 + i * s * 0.12, cy - s * 0.28),
          s * 0.028,
          pinPaint,
        );
      }
      // Glossy OLED glass screen
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy + s * 0.04), width: s * 0.68, height: s * 0.46),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = const Color(0xFF0E1115),
      );
      // Yellow top band + cyan lit pixel bars
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.26, cy - s * 0.11, s * 0.52, s * 0.06),
        Paint()..color = ObsidianColors.stickyYellow.withValues(alpha: 0.85),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.26, cy + s * 0.01, s * 0.36, s * 0.045),
        Paint()..color = const Color(0xFF6CD4F0).withValues(alpha: 0.85),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.26, cy + s * 0.10, s * 0.44, s * 0.04),
        Paint()..color = const Color(0xFF6CD4F0).withValues(alpha: 0.60),
      );
      return;
    }

    if (kind == 'ceramic_cap') {
      final leadPaint = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.038
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - s * 0.11, cy + s * 0.08), Offset(cx - s * 0.11, cy + s * 0.38), leadPaint);
      canvas.drawLine(Offset(cx + s * 0.11, cy + s * 0.08), Offset(cx + s * 0.11, cy + s * 0.38), leadPaint);
      canvas.drawCircle(Offset(cx, cy - s * 0.06), s * 0.24, Paint()..color = const Color(0xFFD18E34));
      canvas.drawCircle(
        Offset(cx - s * 0.06, cy - s * 0.12),
        s * 0.10,
        Paint()..color = const Color(0xFFF0BE6E).withValues(alpha: 0.45),
      );
      return;
    }

    if (kind == 'electrolytic_cap') {
      final leadPaint = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.036
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - s * 0.09, cy + s * 0.20), Offset(cx - s * 0.09, cy + s * 0.40), leadPaint);
      canvas.drawLine(Offset(cx + s * 0.09, cy + s * 0.20), Offset(cx + s * 0.09, cy + s * 0.34), leadPaint);
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy - s * 0.04), width: s * 0.38, height: s * 0.50),
        Radius.circular(s * 0.06),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFF1F385C));
      // Negative polarity silver stripe
      canvas.drawRect(
        Rect.fromLTWH(cx + s * 0.08, cy - s * 0.29, s * 0.08, s * 0.50),
        Paint()..color = const Color(0xFFD6DCE0).withValues(alpha: 0.85),
      );
      // Aluminum top cap
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy - s * 0.26), width: s * 0.36, height: s * 0.12),
        Paint()..color = const Color(0xFFB7BDC1),
      );
      return;
    }

    if (kind == 'jumper_wires') {
      const colors = [
        Color(0xFFDF5C4F),
        Color(0xFFE9A94F),
        Color(0xFFEAD165),
        Color(0xFF69A876),
        Color(0xFF5D92C4),
      ];
      for (var i = 0; i < colors.length; i++) {
        final offset = (i - 2) * s * 0.10;
        final path = Path()
          ..moveTo(cx + offset - s * 0.08, cy - s * 0.30)
          ..cubicTo(
            cx + offset - s * 0.18,
            cy - s * 0.04,
            cx + offset + s * 0.18,
            cy + s * 0.04,
            cx + offset + s * 0.08,
            cy + s * 0.30,
          );
        canvas.drawPath(
          path,
          Paint()
            ..color = colors[i]
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.055
            ..strokeCap = StrokeCap.round,
        );
        // Black DuPont housings
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx + offset - s * 0.08, cy - s * 0.32), width: s * 0.07, height: s * 0.11),
          Paint()..color = const Color(0xFF1A1918),
        );
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx + offset + s * 0.08, cy + s * 0.32), width: s * 0.07, height: s * 0.11),
          Paint()..color = const Color(0xFF1A1918),
        );
      }
      return;
    }

    if (kind == 'esp32_wroom') {
      final bw = s * 0.62;
      final bh = s * 0.78;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh),
          Radius.circular(s * 0.04),
        ),
        Paint()..color = const Color(0xFF2B2D2F),
      );
      // PCB Wi-Fi meander antenna zone at top
      canvas.drawLine(
        Offset(cx - bw * 0.34, cy - bh * 0.32),
        Offset(cx + bw * 0.34, cy - bh * 0.32),
        Paint()
          ..color = const Color(0xFFD6B266)
          ..strokeWidth = s * 0.024,
      );
      canvas.drawLine(
        Offset(cx - bw * 0.34, cy - bh * 0.32),
        Offset(cx - bw * 0.34, cy - bh * 0.22),
        Paint()
          ..color = const Color(0xFFD6B266)
          ..strokeWidth = s * 0.024,
      );
      // Silver RF shield can
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy + bh * 0.06),
            width: bw * 0.76,
            height: bh * 0.50,
          ),
          Radius.circular(s * 0.025),
        ),
        Paint()..color = const Color(0xFFBEC3C6),
      );
      // Castellated edge pads
      final pad = Paint()..color = const Color(0xFFD9BA6B);
      for (var i = 0; i < 8; i++) {
        final py = cy - bh * 0.14 + i * (bh * 0.58 / 7);
        canvas.drawCircle(Offset(cx - bw / 2 + s * 0.015, py), s * 0.018, pad);
        canvas.drawCircle(Offset(cx + bw / 2 - s * 0.015, py), s * 0.018, pad);
      }
      return;
    }

    if (kind == 'arduino_nano') {
      final bw = s * 0.40;
      final bh = s * 0.84;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh),
          Radius.circular(s * 0.045),
        ),
        Paint()..color = const Color(0xFF0E6C7A),
      );
      // Dual 15-pin header dots
      final pin = Paint()..color = const Color(0xFFD9BA6B);
      for (var i = 0; i < 9; i++) {
        final py = cy - bh * 0.38 + i * (bh * 0.76 / 8);
        canvas.drawCircle(Offset(cx - bw * 0.36, py), s * 0.018, pin);
        canvas.drawCircle(Offset(cx + bw * 0.36, py), s * 0.018, pin);
      }
      // Mini-USB port at top
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy - bh / 2 + s * 0.05),
            width: s * 0.16,
            height: s * 0.11,
          ),
          Radius.circular(s * 0.015),
        ),
        Paint()..color = const Color(0xFFC2C7CA),
      );
      // Rotated 45° ATmega328P QFP chip
      canvas.save();
      canvas.translate(cx, cy + s * 0.04);
      canvas.rotate(0.785);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: s * 0.14, height: s * 0.14),
        Paint()..color = const Color(0xFF1A1B1D),
      );
      canvas.restore();
      return;
    }

    if (kind == 'dht22') {
      // 4 silver pins
      final lead = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.032
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 4; i++) {
        final px = cx - s * 0.16 + i * s * 0.106;
        canvas.drawLine(Offset(px, cy + s * 0.18), Offset(px, cy + s * 0.40), lead);
      }
      // Cream-white ribbed sensor body
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - s * 0.08), width: s * 0.56, height: s * 0.58),
          Radius.circular(s * 0.055),
        ),
        Paint()..color = const Color(0xFFE6E1D6),
      );
      // Slotted ventilation grid
      final hole = Paint()..color = const Color(0xFF56514A);
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 4; c++) {
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(cx - s * 0.15 + c * s * 0.10, cy - s * 0.22 + r * s * 0.085),
              width: s * 0.052,
              height: s * 0.042,
            ),
            hole,
          );
        }
      }
      return;
    }

    if (kind == 'hc_sr04') {
      // Blue PCB
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - s * 0.04), width: s * 0.86, height: s * 0.46),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFF1F4E8C),
      );
      // Twin ultrasonic transducer cans
      for (final dx in [-s * 0.22, s * 0.22]) {
        canvas.drawCircle(Offset(cx + dx, cy - s * 0.04), s * 0.17, Paint()..color = const Color(0xFFC8CDD0));
        canvas.drawCircle(Offset(cx + dx, cy - s * 0.04), s * 0.11, Paint()..color = const Color(0xFF3E4448));
      }
      // 4 gold header pins bottom
      final pin = Paint()..color = const Color(0xFFD9BA6B);
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          Offset(cx - s * 0.12 + i * s * 0.08, cy + s * 0.19),
          Offset(cx - s * 0.12 + i * s * 0.08, cy + s * 0.34),
          pin..strokeWidth = s * 0.03,
        );
      }
      return;
    }

    if (kind == 'sg90_servo') {
      // Translucent blue servo housing
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx - s * 0.06, cy + s * 0.06), width: s * 0.52, height: s * 0.50),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFF2874C2),
      );
      // Mounting ears
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx - s * 0.06, cy - s * 0.04), width: s * 0.72, height: s * 0.09),
        Paint()..color = const Color(0xFF2162A6),
      );
      // White horn arm
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - s * 0.18, cy - s * 0.28, s * 0.44, s * 0.10),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFFF0EDE6),
      );
      canvas.drawCircle(Offset(cx - s * 0.10, cy - s * 0.23), s * 0.09, Paint()..color = const Color(0xFFD8D5CE));
      // 3-wire cable
      for (var i = 0; i < 3; i++) {
        const wc = [Color(0xFFE08B3C), Color(0xFFD65142), Color(0xFF5D3A21)];
        canvas.drawLine(
          Offset(cx + s * 0.20, cy + s * 0.16 + i * s * 0.04),
          Offset(cx + s * 0.36, cy + s * 0.24 + i * s * 0.04),
          Paint()
            ..color = wc[i]
            ..strokeWidth = s * 0.032,
        );
      }
      return;
    }

    if (kind == 'relay_4ch') {
      // Dark green/blue PCB
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.88, height: s * 0.62),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFF20384A),
      );
      // 4 blue SRD relay cubes
      for (var i = 0; i < 4; i++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - s * 0.38 + i * s * 0.20, cy - s * 0.20, s * 0.16, s * 0.28),
            Radius.circular(s * 0.025),
          ),
          Paint()..color = const Color(0xFF2C83CF),
        );
      }
      // Green screw terminal block along top
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.38, cy - s * 0.29, s * 0.76, s * 0.09),
        Paint()..color = const Color(0xFF3A8F58),
      );
      // Indicator LEDs bottom
      for (var i = 0; i < 4; i++) {
        canvas.drawCircle(
          Offset(cx - s * 0.30 + i * s * 0.20, cy + s * 0.18),
          s * 0.026,
          Paint()..color = ObsidianColors.coral,
        );
      }
      return;
    }

    if (kind == 'w5500_ethernet') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.84, height: s * 0.56),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFF1F5D3A),
      );
      // Silver RJ45 Ethernet jack
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - s * 0.40, cy - s * 0.20, s * 0.34, s * 0.40),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = const Color(0xFFC1C7CA),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.36, cy - s * 0.10, s * 0.16, s * 0.20),
        Paint()..color = const Color(0xFF1D1D1E),
      );
      // W5500 QFP chip
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx + s * 0.16, cy), width: s * 0.22, height: s * 0.22),
        Paint()..color = const Color(0xFF1B1C1E),
      );
      return;
    }

    if (kind == 'l298_driver') {
      // Iconic red L298N / L298P motor driver PCB
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.78, height: s * 0.74),
          Radius.circular(s * 0.06),
        ),
        Paint()..color = const Color(0xFFA9342D),
      );
      // Tall black ribbed heatsink at top
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - s * 0.12), width: s * 0.44, height: s * 0.32),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = const Color(0xFF1E1E1F),
      );
      for (var i = 0; i < 4; i++) {
        canvas.drawLine(
          Offset(cx - s * 0.15 + i * s * 0.10, cy - s * 0.26),
          Offset(cx - s * 0.15 + i * s * 0.10, cy + s * 0.02),
          Paint()
            ..color = const Color(0xFF424245)
            ..strokeWidth = s * 0.025,
        );
      }
      // Side green motor screw terminals
      canvas.drawRect(
        Rect.fromLTWH(cx - s * 0.37, cy + s * 0.06, s * 0.12, s * 0.22),
        Paint()..color = const Color(0xFF2D7EC4),
      );
      canvas.drawRect(
        Rect.fromLTWH(cx + s * 0.25, cy + s * 0.06, s * 0.12, s * 0.22),
        Paint()..color = const Color(0xFF2D7EC4),
      );
      // Power terminal bottom
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.26), width: s * 0.30, height: s * 0.11),
        Paint()..color = const Color(0xFF3A8F58),
      );
      return;
    }

    if (kind == 'lcd_16x2') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.88, height: s * 0.56),
          Radius.circular(s * 0.04),
        ),
        Paint()..color = const Color(0xFF1E633A),
      );
      // Dark bezel + bright backlit screen
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.03), width: s * 0.72, height: s * 0.36),
        Paint()..color = const Color(0xFF191C1F),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.03), width: s * 0.62, height: s * 0.26),
        Paint()..color = const Color(0xFF6DA64B),
      );
      // 16 gold header pads across top
      for (var i = 0; i < 8; i++) {
        canvas.drawCircle(
          Offset(cx - s * 0.32 + i * s * 0.07, cy - s * 0.21),
          s * 0.018,
          Paint()..color = const Color(0xFFD9BA6B),
        );
      }
      return;
    }

    if (kind == 'resistor') {
      final lead = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.04
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - s * 0.42, cy), Offset(cx + s * 0.42, cy), lead);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.50, height: s * 0.22),
          Radius.circular(s * 0.09),
        ),
        Paint()..color = const Color(0xFFD8B888),
      );
      const bands = [Color(0xFF8C4A27), Color(0xFF1D1D1E), Color(0xFFC93E33), Color(0xFFD6B266)];
      for (var i = 0; i < bands.length; i++) {
        canvas.drawRect(
          Rect.fromLTWH(cx - s * 0.16 + i * s * 0.095, cy - s * 0.11, s * 0.042, s * 0.22),
          Paint()..color = bands[i],
        );
      }
      return;
    }

    if (kind == 'diode') {
      final lead = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.04
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - s * 0.42, cy), Offset(cx + s * 0.42, cy), lead);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.44, height: s * 0.20),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = const Color(0xFF201E1D),
      );
      // Silver cathode band
      canvas.drawRect(
        Rect.fromLTWH(cx + s * 0.10, cy - s * 0.10, s * 0.055, s * 0.20),
        Paint()..color = const Color(0xFFD2D6D8),
      );
      return;
    }

    if (kind == 'led') {
      final lead = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.036
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(cx - s * 0.08, cy + s * 0.12), Offset(cx - s * 0.08, cy + s * 0.34), lead);
      canvas.drawLine(Offset(cx + s * 0.08, cy + s * 0.12), Offset(cx + s * 0.08, cy + s * 0.40), lead);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - s * 0.08), width: s * 0.34, height: s * 0.42),
          Radius.circular(s * 0.17),
        ),
        Paint()..color = const Color(0xFFD95B4F),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy + s * 0.11), width: s * 0.40, height: s * 0.06),
        Paint()..color = const Color(0xFFC2463A),
      );
      return;
    }

    if (kind == 'transistor_to92') {
      final lead = Paint()
        ..color = const Color(0xFFBFC4C6)
        ..strokeWidth = s * 0.032
        ..strokeCap = StrokeCap.round;
      for (final dx in [-s * 0.12, 0.0, s * 0.12]) {
        canvas.drawLine(Offset(cx + dx, cy + s * 0.12), Offset(cx + dx, cy + s * 0.38), lead);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - s * 0.06), width: s * 0.40, height: s * 0.38),
          Radius.circular(s * 0.08),
        ),
        Paint()..color = const Color(0xFF232221),
      );
      return;
    }

    if (kind == 'power_module') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.80, height: s * 0.48),
          Radius.circular(s * 0.05),
        ),
        Paint()..color = const Color(0xFF1F4E8C),
      );
      // Electrolytic caps left & right
      canvas.drawCircle(Offset(cx - s * 0.24, cy), s * 0.11, Paint()..color = const Color(0xFFC2C8CA));
      canvas.drawCircle(Offset(cx + s * 0.24, cy), s * 0.11, Paint()..color = const Color(0xFFC2C8CA));
      // Gray SMD inductor
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy + s * 0.04), width: s * 0.24, height: s * 0.22),
          Radius.circular(s * 0.03),
        ),
        Paint()..color = const Color(0xFF4F5356),
      );
      // Blue trimmer pot
      canvas.drawRect(
        Rect.fromCenter(center: Offset(cx, cy - s * 0.15), width: s * 0.16, height: s * 0.10),
        Paint()..color = const Color(0xFF2E8BD4),
      );
      return;
    }
    final boardColor = switch (kind) {
      'mcu_board' => const Color(0xFF23302A),
      'sensor_module' => const Color(0xFF24303B),
      'actuator_block' => const Color(0xFF332B24),
      'rf_module' => const Color(0xFF3B2624),
      'power_board' => const Color(0xFF2F2D21),
      'display_panel' => const Color(0xFF222429),
      _ => const Color(0xFF272421),
    };

    final board = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: s * 0.76, height: s * 0.58),
      Radius.circular(s * 0.08),
    );
    canvas.drawRRect(board, Paint()..color = boardColor);
    canvas.drawRRect(
      board,
      Paint()
        ..color = ObsidianColors.outlineStrong.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Metallic pins
    final pinPaint = Paint()..color = ObsidianColors.sand.withValues(alpha: 0.75);
    for (var i = 0; i < 5; i++) {
      final px = cx - s * 0.26 + i * s * 0.13;
      canvas.drawCircle(Offset(px, cy - s * 0.22), s * 0.025, pinPaint);
      canvas.drawCircle(Offset(px, cy + s * 0.22), s * 0.025, pinPaint);
    }

    // Inner IC die
    final ic = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: s * 0.30, height: s * 0.26),
      Radius.circular(s * 0.03),
    );
    canvas.drawRRect(ic, Paint()..color = const Color(0xFF171412));
    canvas.drawCircle(
      Offset(cx - s * 0.09, cy - s * 0.07),
      s * 0.02,
      Paint()..color = ObsidianColors.sage.withValues(alpha: 0.65),
    );
  }

  @override
  bool shouldRepaint(covariant _FootprintPainter old) => old.kind != kind;
}
