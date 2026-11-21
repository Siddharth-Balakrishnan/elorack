import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';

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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.search_off_rounded, color: AppColors.warning),
            const SizedBox(width: 8),
            const Text('SKU Not Found'),
          ],
        ),
        content: Text(
          'No component in EloRack matches "$searchedCode". Would you like to create a new component with this SKU?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
              context.push('/component/new?sku=${Uri.encodeComponent(searchedCode)}');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Create Component'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GlassBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.catCommunication,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scan Hardware Barcode',
                          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        Text(
                          'Point at QR, barcode, or enter SKU manually',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (_scannerController != null && !_cameraHasError)
                    IconButton.filledTonal(
                      icon: const Icon(Icons.flash_on_rounded, size: 20),
                      onPressed: () => _scannerController?.toggleTorch(),
                    ),
                ],
              ),
            ),

            // Scanner Viewfinder
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: GlassCard(
                  borderRadius: 24,
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Live Scanner or Fallback
                        if (!_cameraHasError && _scannerController != null)
                          MobileScanner(
                            controller: _scannerController!,
                            onDetect: (capture) {
                              final List<Barcode> barcodes = capture.barcodes;
                              for (final barcode in barcodes) {
                                if (barcode.rawValue != null) {
                                  _handleBarcode(barcode.rawValue!);
                                  break;
                                }
                              }
                            },
                            errorBuilder: (context, error) {
                              return _buildFallbackCameraBox(error.toString());
                            },
                          )
                        else
                          _buildFallbackCameraBox('Camera not available on this platform/device'),

                        // Viewfinder Frame Overlay
                        Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.8),
                              width: 2.5,
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Stack(
                            children: [
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: AppColors.primary, width: 3),
                                      left: BorderSide(color: AppColors.primary, width: 3),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      top: BorderSide(color: AppColors.primary, width: 3),
                                      right: BorderSide(color: AppColors.primary, width: 3),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 8,
                                left: 8,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.primary, width: 3),
                                      left: BorderSide(color: AppColors.primary, width: 3),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  decoration: const BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.primary, width: 3),
                                      right: BorderSide(color: AppColors.primary, width: 3),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Scan guide label
                        Positioned(
                          bottom: 20,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Align barcode or SKU in frame',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Manual SKU Lookup & Quick Test Chips
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassCard(
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _manualLookupController,
                            decoration: const InputDecoration(
                              hintText: 'Manual SKU lookup (e.g. MCU-ESP32-32D)...',
                              hintStyle: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                              border: InputBorder.none,
                            ),
                            style: const TextStyle(fontSize: 13),
                            onSubmitted: _handleBarcode,
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => _handleBarcode(_manualLookupController.text),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: const Text('Lookup'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'QUICK-TEST SEED SKUS (EMULATOR / DESKTOP)',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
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
                            label: Text(sku, style: const TextStyle(fontSize: 11)),
                            backgroundColor: Colors.white.withValues(alpha: 0.8),
                            side: BorderSide(color: AppColors.glassBorder),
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
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackCameraBox(String message) {
    return Container(
      color: const Color(0xFF0F172A).withValues(alpha: 0.85),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: Colors.white70,
                size: 48,
              ),
              const SizedBox(height: 12),
              const Text(
                'Camera Viewfinder',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Use the Manual SKU Lookup or Quick-Test chips below on emulator/desktop.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
