import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/glass_background.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _manualLookupController = TextEditingController();
  MobileScannerController? _scannerController;
  bool _isProcessing = false;
  bool _cameraHasError = false;

  final List<String> _demoSkus = [
    'MCU-ESP32-32D',
    'MCU-NANO-R3',
    'SEN-DHT22-AM',
    'SEN-HC-SR04',
    'ACT-SG90-9G',
    'PWR-RLY-4CH',
    'COM-W5500-SPI',
    'COM-PN532-V3',
  ];

  @override
  void initState() {
    super.initState();
    try {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        returnImage: false,
      );
    } catch (_) {
      _cameraHasError = true;
    }
  }

  @override
  void dispose() {
    _manualLookupController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  void _handleBarcode(String rawValue) {
    if (_isProcessing) return;
    _isProcessing = true;

    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      _isProcessing = false;
      return;
    }

    final settings = context.read<SettingsProvider>();
    if (settings.barcodeVibrate) {
      HapticFeedback.mediumImpact();
    }

    final inventory = context.read<InventoryProvider>();
    final comp = inventory.getComponentBySku(trimmed) ??
        inventory.getComponentById(trimmed);

    if (comp != null) {
      context.push('/component/${comp.id}').then((_) {
        _isProcessing = false;
      });
    } else {
      _showNotFoundDialog(trimmed);
    }
  }

  void _showNotFoundDialog(String searchedCode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SKU Not Found'),
        content: Text(
          'No component in EloRack matches "$searchedCode". Would you like to create a new component with this SKU?',
        ),
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
            },
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
              context.push('/component/new?sku=${Uri.encodeComponent(searchedCode)}');
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text('Create Component'),
          ),
        ],
      ),
    ).then((_) {
      _isProcessing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Clean typographic header (no square icon badge)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan',
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Point at a barcode, QR code, or enter a SKU',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontSize: 13,
                                color: AppColors.textSubtitle,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (_scannerController != null && !_cameraHasError)
                    IconButton(
                      tooltip: 'Toggle torch',
                      icon: const Icon(Icons.flash_on_rounded, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border, width: 1),
                        minimumSize: const Size(40, 40),
                      ),
                      onPressed: () => _scannerController?.toggleTorch(),
                    ),
                ],
              ),
            ),

            // Scanner Viewfinder with dark translucent scrim outside reticle
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(17),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const reticleSize = 220.0;
                        final reticleRect = Rect.fromCenter(
                          center: Offset(
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                          ),
                          width: reticleSize,
                          height: reticleSize,
                        );

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            // Live camera or clean fallback
                            if (!_cameraHasError && _scannerController != null)
                              MobileScanner(
                                controller: _scannerController!,
                                onDetect: (capture) {
                                  for (final barcode in capture.barcodes) {
                                    if (barcode.rawValue != null) {
                                      _handleBarcode(barcode.rawValue!);
                                      break;
                                    }
                                  }
                                },
                                errorBuilder: (context, error) {
                                  return _buildFallbackCameraBox();
                                },
                              )
                            else
                              _buildFallbackCameraBox(),

                            // Dark translucent scrim outside reticle cutout
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _ScannerScrimPainter(
                                  cutoutRect: reticleRect,
                                  borderRadius: 18,
                                ),
                              ),
                            ),

                            // Subtle target frame corners
                            Positioned.fromRect(
                              rect: reticleRect,
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _ReticleCornerPainter(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),

                            // Guide label below reticle
                            Positioned(
                              top: reticleRect.bottom + 18,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A).withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Align barcode or SKU in frame',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // Manual SKU Lookup (+ debug-only quick test chips)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _manualLookupController,
                          style: AppTypography.mono(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            fillColor: AppColors.surface,
                            hintText: 'Enter SKU (e.g. ESP32-32D)',
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppColors.border, width: 1),
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppColors.textTertiary,
                              size: 20,
                            ),
                          ),
                          onSubmitted: _handleBarcode,
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: () => _handleBarcode(_manualLookupController.text),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                          ),
                          child: const Text('Lookup'),
                        ),
                      ),
                    ],
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'DEBUG QUICK-TEST SKUS',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _demoSkus.map((sku) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(
                                sku,
                                style: AppTypography.mono(fontSize: 11),
                              ),
                              backgroundColor: AppColors.surface,
                              side: const BorderSide(color: AppColors.border, width: 1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onPressed: () {
                                _manualLookupController.text = sku;
                                _handleBarcode(sku);
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackCameraBox() {
    return Container(
      color: const Color(0xFF0F172A),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: Colors.white54,
                size: 36,
              ),
              const SizedBox(height: 10),
              const Text(
                'Camera unavailable',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Use manual SKU lookup below on emulators or desktop.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannerScrimPainter extends CustomPainter {
  final Rect cutoutRect;
  final double borderRadius;

  const _ScannerScrimPainter({
    required this.cutoutRect,
    required this.borderRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullPath = Path()..addRect(Offset.zero & size);
    final holePath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(cutoutRect, Radius.circular(borderRadius)),
      );
    final scrimPath = Path.combine(PathOperation.difference, fullPath, holePath);

    canvas.drawPath(
      scrimPath,
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.56),
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerScrimPainter oldDelegate) {
    return oldDelegate.cutoutRect != cutoutRect ||
        oldDelegate.borderRadius != borderRadius;
  }
}

class _ReticleCornerPainter extends CustomPainter {
  final Color color;

  const _ReticleCornerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      borderPaint,
    );

    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    const len = 24.0;
    const r = 18.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
        ..lineTo(len, 0),
      cornerPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, 0)
        ..lineTo(size.width - r, 0)
        ..arcToPoint(Offset(size.width, r), radius: const Radius.circular(r))
        ..lineTo(size.width, len),
      cornerPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - len)
        ..lineTo(0, size.height - r)
        ..arcToPoint(Offset(r, size.height), radius: const Radius.circular(r), clockwise: false)
        ..lineTo(len, size.height),
      cornerPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width - r, size.height)
        ..arcToPoint(
          Offset(size.width, size.height - r),
          radius: const Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(size.width, size.height - len),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ReticleCornerPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
