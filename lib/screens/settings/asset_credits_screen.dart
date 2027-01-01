import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/assets/hardware_asset_registry.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_doodles.dart';
import '../../core/widgets/studio_header.dart';

class AssetCreditsScreen extends StatelessWidget {
  const AssetCreditsScreen({super.key});

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final registry = HardwareAssetRegistry.instance;
    final activeSources = registry.effectiveSources;
    final plannedSources = registry.plannedSources;

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: 'Asset credits',
                titleFontSize: 28,
                titleColor: ObsidianColors.sand,
                onBack: () => context.pop(),
                trailing: const SmilingChipDoodle(size: 46, rotation: 0.28),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    6,
                    ObsidianTokens.pagePaddingH,
                    36,
                  ),
                  children: [
                    // Atmospheric original vector workbench banner (NOT cropped from reference!)
                    const _WorkbenchVectorBanner(),
                    const SizedBox(height: 16),

                    Text(
                      'ACTIVE IN THIS BUILD',
                      style: ObsidianTypography.sans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.sage,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < activeSources.length; i++) ...[
                      _sourceCard(
                        context,
                        source: activeSources[i],
                        variant: i,
                        assetId: i == 0 ? 'esp32_wroom_32d' : 'dip8_ic',
                      ),
                      const SizedBox(height: 12),
                    ],

                    const SizedBox(height: 12),
                    Text(
                      'COMPONENT CATALOGUE & SPECIFICATION DICTIONARY',
                      style: ObsidianTypography.sans(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.sand,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OrganicSurface(
                      variant: 3,
                      color: ObsidianColors.surfacePrimary,
                      borderColor: ObsidianColors.outlineSubtle,
                      waveAmplitude: 4.0,
                      cornerRadius: 24,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'KiCad 8.0.8 Official Symbol Libraries (Metadata Only)',
                            style: ObsidianTypography.sans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Actively bundled for the offline searchable component catalogue (1,242 unique entries) and technical specification dictionary. This covers factual names, MPNs, footprints, and datasheet URLs — NOT hardware illustrations (KiCad 3D renders remain planned).',
                            style: ObsidianTypography.sans(
                              fontSize: 12,
                              color: ObsidianColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ObsidianColors.sageTint,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: ObsidianColors.sageBorder,
                              ),
                            ),
                            child: Text(
                              'CC-BY-SA-4.0 WITH KiCad-libraries-exception',
                              style: ObsidianTypography.mono(
                                fontSize: 10,
                                color: ObsidianColors.sage,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (plannedSources.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'PLANNED UPSTREAM SOURCES (NOT YET IMPORTED)',
                        style: ObsidianTypography.sans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ObsidianColors.textMuted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < plannedSources.length; i++) ...[
                        _sourceCard(
                          context,
                          source: plannedSources[i],
                          variant: i + 2,
                          assetId: plannedSources[i].representativeAssetId ?? 'dip8_ic',
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],

                    const SizedBox(height: 10),
                    const Divider(height: 1, color: ObsidianColors.outline),
                    const SizedBox(height: 14),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          size: 20,
                          color: ObsidianColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Asset sources are attributed to their respective creators. EloRack is an independent project and is not officially affiliated with any of the above projects. Bundled fonts (Inter, JetBrains Mono, Caveat) are distributed under the SIL Open Font License 1.1.',
                            style: ObsidianTypography.sans(
                              fontSize: 12.5,
                              color: ObsidianColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    SizedBox(
                      height: 76,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerRight,
                        children: const [
                          Positioned(
                            left: -14,
                            bottom: -14,
                            child: CoffeeRingMark(size: 86, opacity: 0.45),
                          ),
                          Positioned(
                            right: 8,
                            bottom: 12,
                            child: MakerEasterEggText(
                              text: 'Open Source Makes → ♡',
                              rotation: -0.06,
                              fontSize: 20,
                              underline: false,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sourceCard(
    BuildContext context, {
    required HardwareAssetSource source,
    required int variant,
    required String assetId,
  }) {
    return OrganicSurface(
      variant: variant,
      color: ObsidianColors.surfacePrimary,
      borderColor: ObsidianColors.outlineSubtle,
      waveAmplitude: 5.0,
      cornerRadius: 28,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      child: Row(
        children: [
          HardwareIllustration.byAssetId(assetId: assetId, size: 70),
          Container(
            width: 1,
            height: 62,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            color: ObsidianColors.outline,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        source.name,
                        style: ObsidianTypography.sans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ObsidianColors.textPrimary,
                        ),
                      ),
                    ),
                    if (source.isPlanned)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Planned',
                          style: ObsidianTypography.sans(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  source.description,
                  style: ObsidianTypography.sans(
                    fontSize: 12,
                    color: ObsidianColors.textSecondary,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3.5,
                      ),
                      decoration: BoxDecoration(
                        color: ObsidianColors.sageTint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: ObsidianColors.sageBorder),
                      ),
                      child: Text(
                        source.licenseId,
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ObsidianColors.sage,
                        ),
                      ),
                    ),
                    if (source.licenseExtra != null)
                      Text(
                        source.licenseExtra!,
                        style: ObsidianTypography.sans(
                          fontSize: 11,
                          color: ObsidianColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (source.repositoryUrl.isNotEmpty) ...[
            const SizedBox(width: 8),
            Material(
              color: ObsidianColors.surfaceSecondary,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openUrl(context, source.repositoryUrl),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ObsidianColors.outline),
                  ),
                  child: const Icon(
                    Icons.open_in_new_rounded,
                    size: 17,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Original vector workbench hero banner depicting labeled drawers, green cutting
/// mat, solder spool, warm brass lamp glow, and smiling-chip coffee mug.
class _WorkbenchVectorBanner extends StatelessWidget {
  const _WorkbenchVectorBanner();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 148,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: ObsidianColors.outline),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _WorkbenchScenePainter()),
            Positioned(
              right: 10,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: ObsidianColors.canvas.withValues(alpha: 0.70),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Original vector art',
                  style: ObsidianTypography.sans(
                    fontSize: 9.5,
                    color: ObsidianColors.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkbenchScenePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Warm obsidian room gradient lit by desk lamp at top-right
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: const [
            Color(0xFF171412),
            Color(0xFF211B16),
            Color(0xFF3E2D1A),
          ],
        ).createShader(Offset.zero & size),
    );

    // Lamp light cone
    final cone = Path()
      ..moveTo(w * 0.80, h * 0.14)
      ..lineTo(w * 0.99, h * 0.95)
      ..lineTo(w * 0.42, h * 0.95)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.6, -0.6),
          radius: 1.0,
          colors: [
            ObsidianColors.amber.withValues(alpha: 0.36),
            ObsidianColors.amber.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );

    // Desk surface
    canvas.drawRect(
      Rect.fromLTWH(0, h * 0.78, w, h * 0.22),
      Paint()..color = const Color(0xFF1C1713),
    );

    // Green self-healing cutting mat
    final mat = Path()
      ..moveTo(w * 0.22, h * 0.79)
      ..lineTo(w * 0.68, h * 0.79)
      ..lineTo(w * 0.74, h * 0.98)
      ..lineTo(w * 0.16, h * 0.98)
      ..close();
    canvas.drawPath(mat, Paint()..color = const Color(0xFF244234));
    final gridPaint = Paint()
      ..color = ObsidianColors.sage.withValues(alpha: 0.26)
      ..strokeWidth = 0.7;
    for (var i = 1; i < 6; i++) {
      final y = h * (0.79 + i * 0.032);
      canvas.drawLine(Offset(w * 0.20, y), Offset(w * 0.70, y), gridPaint);
    }

    // Stacked translucent organizer bins ("ICs", "Sensors", "Modules")
    final labels = ['ICs', 'Sensors', 'Modules'];
    for (var i = 0; i < 3; i++) {
      final top = h * (0.19 + i * 0.195);
      final bin = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, top, w * 0.22, h * 0.18),
        const Radius.circular(6),
      );
      canvas.drawRRect(bin, Paint()..color = const Color(0xFF5D574F).withValues(alpha: 0.55));
      canvas.drawRRect(
        bin,
        Paint()
          ..color = ObsidianColors.textSecondary.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke,
      );
      // Cream masking-tape label
      final tag = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.37, top + h * 0.09),
          width: w * 0.13,
          height: h * 0.09,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(tag, Paint()..color = ObsidianColors.sand.withValues(alpha: 0.85));
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(
            fontFamily: 'Caveat',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: ObsidianColors.stickyInk,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(w * 0.37 - tp.width / 2, top + h * 0.09 - tp.height / 2));
    }

    // Potted botanical leaves (left)
    final leafPaint = Paint()..color = const Color(0xFF5A7548).withValues(alpha: 0.85);
    final leafLight = Paint()..color = const Color(0xFF7D9A62).withValues(alpha: 0.78);
    canvas.drawOval(Rect.fromLTWH(w * 0.03, h * 0.16, 36, 20), leafPaint);
    canvas.drawOval(Rect.fromLTWH(w * 0.09, h * 0.24, 42, 22), leafLight);
    canvas.drawOval(Rect.fromLTWH(w * 0.01, h * 0.34, 48, 22), leafPaint);
    canvas.drawOval(Rect.fromLTWH(w * 0.11, h * 0.44, 38, 20), leafLight);
    canvas.drawOval(Rect.fromLTWH(w * 0.06, h * 0.56, 34, 18), leafPaint);

    // Solder spool (mid-right)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.62, h * 0.52, w * 0.09, h * 0.27),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFF8C8982),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.61, h * 0.48, w * 0.11, h * 0.08),
      Paint()..color = const Color(0xFF47423C),
    );

    // Matte ceramic coffee mug with tiny smile
    final mug = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.76, h * 0.44, w * 0.13, h * 0.36),
      const Radius.circular(8),
    );
    canvas.drawRRect(mug, Paint()..color = const Color(0xFF28221D));
    canvas.drawArc(
      Rect.fromLTWH(w * 0.87, h * 0.50, w * 0.055, h * 0.22),
      -1.4,
      2.8,
      false,
      Paint()
        ..color = const Color(0xFF28221D)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    // Tiny glowing chip smile on mug
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.825, h * 0.62), width: 18, height: 16),
        const Radius.circular(3),
      ),
      Paint()
        ..color = ObsidianColors.doodleCream.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    final dot = Paint()..color = ObsidianColors.doodleCream.withValues(alpha: 0.85);
    canvas.drawCircle(Offset(w * 0.816, h * 0.605), 1.1, dot);
    canvas.drawCircle(Offset(w * 0.834, h * 0.605), 1.1, dot);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(w * 0.825, h * 0.625), width: 8, height: 6),
      0.15,
      2.8,
      false,
      Paint()
        ..color = ObsidianColors.doodleCream.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    // Brass desk lamp shade (top-right)
    final shade = Path()
      ..moveTo(w * 0.74, h * 0.14)
      ..quadraticBezierTo(w * 0.84, -h * 0.02, w * 0.96, h * 0.06)
      ..close();
    canvas.drawPath(shade, Paint()..color = const Color(0xFF1A1613));
    canvas.drawLine(
      Offset(w * 0.74, h * 0.14),
      Offset(w * 0.96, h * 0.06),
      Paint()
        ..color = const Color(0xFFF3C982)
        ..strokeWidth = 2.6,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
