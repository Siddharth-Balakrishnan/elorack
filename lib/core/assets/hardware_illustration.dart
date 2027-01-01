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
  final ComponentCategory fallbackCategory;
  final double size;
  final BoxFit fit;

  const HardwareIllustration({
    super.key,
    required this.component,
    this.size = 76,
    this.fit = BoxFit.contain,
  })  : assetIdOverride = null,
        fallbackCategory = ComponentCategory.misc;

  const HardwareIllustration.byAssetId({
    super.key,
    required String assetId,
    this.size = 76,
    this.fit = BoxFit.contain,
    this.fallbackCategory = ComponentCategory.misc,
  })  : component = null,
        assetIdOverride = assetId;

  @override
  Widget build(BuildContext context) {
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

    // Generic PCB / IC footprint styled harmoniously for Obsidian Studio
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
