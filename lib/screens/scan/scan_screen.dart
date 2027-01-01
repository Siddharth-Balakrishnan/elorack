import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_feedback.dart';
import '../../core/widgets/studio_selectors.dart';
import '../../models/hardware_component.dart';
import '../../models/workbench_layout.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../services/file_export_helper.dart';
import '../../widgets/low_stock_sheet.dart';
import '../../widgets/quick_add_sheet.dart';

class ScanScreen extends StatefulWidget {
  /// Passed from the bottom-navigation shell so camera hardware is paused
  /// whenever the Scan tab is hidden inside IndexedStack.
  final bool isTabActive;

  const ScanScreen({
    super.key,
    this.isTabActive = true,
  });

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _manualController = TextEditingController();
  MobileScannerController? _scannerController;
  late final AnimationController _scanLineController;

  bool _isManualMode = false;
  bool _isBulkMode = false;
  bool _torchOn = false;
  bool _isProcessing = false;
  bool _cameraHasError = false;
  String? _lastDetectedCode;
  DateTime? _lastDetectedAt;

  // Bulk scan session queue (suppresses unintended duplicates; never mutates stock)
  final List<String> _bulkCodes = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _initScanner();
  }

  void _initScanner() {
    try {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        returnImage: false,
        autoStart: widget.isTabActive && !_isManualMode,
      );
    } catch (_) {
      _cameraHasError = true;
    }
  }

  @override
  void didUpdateWidget(covariant ScanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isTabActive != widget.isTabActive) {
      _syncCameraState();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_scannerController == null || _cameraHasError) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _safeStopCamera();
    } else if (state == AppLifecycleState.resumed) {
      _syncCameraState();
    }
  }

  void _syncCameraState() {
    if (_scannerController == null || _cameraHasError) return;
    if (widget.isTabActive && !_isManualMode) {
      _safeStartCamera();
    } else {
      _safeStopCamera();
    }
  }

  Future<void> _safeStartCamera() async {
    try {
      await _scannerController?.start();
    } catch (_) {
      // Camera may be unavailable on desktop/emulator
    }
  }

  Future<void> _safeStopCamera() async {
    try {
      await _scannerController?.stop();
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scanLineController.dispose();
    _manualController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    if (_scannerController == null || _cameraHasError) return;
    try {
      await _scannerController!.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {}
  }

  void _setMode({required bool manual}) {
    if (_isManualMode == manual) return;
    setState(() => _isManualMode = manual);
    _syncCameraState();
  }

  Future<void> _handleBarcode(
    String rawValue, {
    bool isManual = false,
  }) async {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return;

    // Suppress repeated rapid identical barcode frames
    final now = DateTime.now();
    if (!isManual &&
        _lastDetectedCode == trimmed &&
        _lastDetectedAt != null &&
        now.difference(_lastDetectedAt!).inMilliseconds < 1800) {
      return;
    }

    if (_isProcessing) return;
    _isProcessing = true;
    _lastDetectedCode = trimmed;
    _lastDetectedAt = now;

    final settings = context.read<SettingsProvider>();
    if (settings.barcodeVibrate) {
      HapticFeedback.mediumImpact();
    }

    final inventory = context.read<InventoryProvider>();
    final workbench = context.read<WorkbenchProvider>();
    final comp = inventory.getComponentBySku(trimmed) ??
        inventory.getComponentById(trimmed);

    await workbench.recordScan(
      code: trimmed,
      componentId: comp?.id,
      isManual: isManual,
    );

    if (!mounted) {
      _isProcessing = false;
      return;
    }

    if (_isBulkMode && !isManual) {
      if (!_bulkCodes.any((c) => c.toLowerCase() == trimmed.toLowerCase())) {
        setState(() => _bulkCodes.insert(0, trimmed));
      }
      StudioFeedback.success(
        context,
        comp != null
            ? 'Added ${comp.name} to bulk queue'
            : 'Queued unknown code: $trimmed',
      );
      _isProcessing = false;
      return;
    }

    if (comp != null) {
      // Stop camera with a short safety timeout so a slow hardware release
      // never blocks immediate navigation to Component Details!
      try {
        await _safeStopCamera().timeout(const Duration(milliseconds: 250));
      } catch (_) {}
      if (!mounted) {
        _isProcessing = false;
        return;
      }
      context.push('/component/${comp.id}').whenComplete(() {
        _isProcessing = false;
        if (mounted) _syncCameraState();
      });
    } else {
      _showUnknownCodeDialog(trimmed);
    }
  }

  void _showUnknownCodeDialog(String code) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('SKU Not Found'),
        content: Text(
          'No component matches "$code". Retry scanning, enter another SKU, or create a new component pre-filled with this identifier.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
            },
            child: const Text('Retry'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _isProcessing = false;
              context.push('/component/new?sku=${Uri.encodeComponent(code)}');
            },
            child: const Text('Add Component'),
          ),
        ],
      ),
    ).then((_) => _isProcessing = false);
  }

  Future<void> _showGalleryNotice() async {
    if (_isProcessing) return;
    final source = await StudioSelectSheet.show<String>(
      context,
      title: 'Scan from Image',
      subtitle: 'Decoded 100% offline on your device',
      searchable: false,
      options: const [
        StudioOption(
          value: 'gallery',
          label: 'Photo Gallery',
          subtitle: 'Choose an image from device photos',
          icon: Icons.photo_library_outlined,
          color: ObsidianColors.sage,
        ),
        StudioOption(
          value: 'files',
          label: 'Files',
          subtitle: 'Browse local image files & downloads',
          icon: Icons.folder_open_rounded,
          color: ObsidianColors.sand,
        ),
      ],
    );
    if (source == null || !mounted) return;

    await _safeStopCamera();
    String? tempPath;
    try {
      tempPath = source == 'gallery'
          ? await FileExportHelper.pickPhotoFromGalleryPath()
          : await FileExportHelper.pickImagePath();
      if (!mounted) return;
      if (tempPath == null || tempPath.isEmpty) {
        if (!Platform.isAndroid) {
          StudioFeedback.info(
            context,
            '${source == 'gallery' ? 'Photo Gallery' : 'Files'} uses the native Android picker. Use Manual Entry on desktop.',
          );
        }
        return;
      }

      final controller = _scannerController;
      if (controller == null) {
        StudioFeedback.error(context, 'Scanner engine is unavailable.');
        return;
      }

      final capture = await controller.analyzeImage(tempPath);
      if (!mounted) return;
      final codes = capture?.barcodes
              .map((b) => b.rawValue?.trim() ?? '')
              .where((v) => v.isNotEmpty)
              .toSet()
              .toList() ??
          const <String>[];

      if (codes.isEmpty) {
        StudioFeedback.warning(
          context,
          'No QR code or supported barcode was detected in that image.',
        );
        return;
      }

      if (codes.length == 1) {
        await _handleBarcode(codes.first, isManual: true);
        return;
      }

      final inv = context.read<InventoryProvider>();
      final chosen = await StudioSelectSheet.show<String>(
        context,
        title: 'Multiple Codes Found',
        subtitle: 'Select which barcode/QR code to look up',
        options: codes.map((c) {
          final match = inv.getComponentBySku(c) ?? inv.getComponentById(c);
          return StudioOption(
            value: c,
            label: match?.name ?? c,
            subtitle: match != null ? 'SKU: ${match.sku}' : 'Not in inventory',
            icon: match != null
                ? Icons.check_circle_outline_rounded
                : Icons.qr_code_2_rounded,
            color: match != null ? ObsidianColors.sage : ObsidianColors.amber,
          );
        }).toList(),
      );
      if (chosen != null && mounted) {
        await _handleBarcode(chosen, isManual: true);
      }
    } catch (e) {
      if (mounted) {
        StudioFeedback.error(
          context,
          'Could not decode selected image: ${e.toString().replaceAll('Exception: ', '')}',
        );
      }
    } finally {
      if (tempPath != null && tempPath.contains('elorack_scan_')) {
        try {
          final f = File(tempPath);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }
      if (mounted && !_isProcessing) {
        _syncCameraState();
      }
    }
  }

  void _showAllHistorySheet(
    BuildContext context,
    List<ScanHistoryEntry> history,
    InventoryProvider inventory,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        decoration: const BoxDecoration(
          color: ObsidianColors.surfacePrimary,
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(color: ObsidianColors.outline),
            left: BorderSide(color: ObsidianColors.outline),
            right: BorderSide(color: ObsidianColors.outline),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: ObsidianColors.outlineStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      'Scan History',
                      style: ObsidianTypography.sans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (history.isNotEmpty)
                      TextButton(
                        onPressed: () async {
                          await context
                              .read<WorkbenchProvider>()
                              .clearScanHistory();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: const Text(
                          'Clear',
                          style: TextStyle(color: ObsidianColors.coral),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: history.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final entry = history[i];
                      final comp = entry.componentId != null
                          ? inventory.getComponentById(entry.componentId!)
                          : inventory.getComponentBySku(entry.code);
                      return _buildRecentScanRow(
                        context,
                        entry: entry,
                        component: comp,
                        onTapOverride: () {
                          Navigator.pop(ctx);
                          if (comp != null) {
                            context.push('/component/${comp.id}');
                          } else {
                            _manualController.text = entry.code;
                            _setMode(manual: true);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final settings = context.watch<SettingsProvider>();
    final workbench = context.watch<WorkbenchProvider>();
    final lowStockCount = inventory.lowStockComponents.length;
    final history = workbench.scanHistory;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return StudioBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  8,
                  ObsidianTokens.pagePaddingH,
                  ObsidianTokens.dockClearance + 36 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'Scan',
                          style: ObsidianTypography.sans(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: ObsidianColors.textPrimary,
                            letterSpacing: -0.9,
                            height: 1.05,
                          ),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Low stock alerts',
                        child: InkWell(
                          onTap: () => LowStockSheet.show(context),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfaceSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: ObsidianColors.outline),
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 20,
                                  color: ObsidianColors.textPrimary,
                                ),
                                if (lowStockCount > 0 && settings.lowStockAlerts)
                                  Positioned(
                                    right: 7,
                                    top: 7,
                                    child: Container(
                                      width: 7,
                                      height: 7,
                                      decoration: const BoxDecoration(
                                        color: ObsidianColors.coral,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        color: ObsidianColors.sand,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => QuickAddSheet.show(
                            context,
                            onAddComponent: () => context.push('/component/new'),
                            onAddProject: () => context.push('/project/new'),
                            onNewOrder: () => context.push('/orders/new'),
                          ),
                          child: const SizedBox(
                            width: 38,
                            height: 38,
                            child: Icon(
                              Icons.add_rounded,
                              size: 22,
                              color: ObsidianColors.textInverse,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Segmented Control: Scan | Manual Entry
                  Container(
                    height: 46,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfacePrimary,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ObsidianColors.outline),
                    ),
                    child: Row(
                      children: [
                        _segmentTab(
                          label: 'Scan',
                          icon: Icons.center_focus_weak_rounded,
                          selected: !_isManualMode,
                          onTap: () => _setMode(manual: false),
                        ),
                        _segmentTab(
                          label: 'Manual Entry',
                          icon: Icons.keyboard_outlined,
                          selected: _isManualMode,
                          onTap: () => _setMode(manual: true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (!_isManualMode) ...[
                    // Camera Viewfinder Container
                    ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        height: 290,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1715),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
                            width: 1,
                          ),
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Live Camera or Honest Unavailable State
                            if (!_cameraHasError &&
                                _scannerController != null &&
                                widget.isTabActive)
                              MobileScanner(
                                controller: _scannerController!,
                                onDetect: (capture) {
                                  for (final b in capture.barcodes) {
                                    if (b.rawValue != null) {
                                      _handleBarcode(b.rawValue!);
                                      break;
                                    }
                                  }
                                },
                                errorBuilder: (context, error) =>
                                    _buildCameraUnavailable(),
                              )
                            else
                              _buildCameraUnavailable(),

                            // Subtle dark scrim outside sage reticle (beam only when camera active!)
                            IgnorePointer(
                              child: CustomPaint(
                                painter: _ScanReticlePainter(
                                  lineProgress:
                                      reducedMotion ? 0.5 : _scanLineController.value,
                                  animation: _scanLineController,
                                  animate: !reducedMotion &&
                                      !_cameraHasError &&
                                      widget.isTabActive,
                                  showBeam: !_cameraHasError && widget.isTabActive,
                                ),
                              ),
                            ),

                            // Torch control pill (top-left)
                            Positioned(
                              top: 12,
                              left: 12,
                              child: Material(
                                color: ObsidianColors.canvas.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(999),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: _toggleTorch,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: _torchOn
                                            ? ObsidianColors.sand
                                            : ObsidianColors.outline,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          _torchOn
                                              ? Icons.bolt_rounded
                                              : Icons.flash_off_rounded,
                                          size: 16,
                                          color: _torchOn
                                              ? ObsidianColors.sand
                                              : ObsidianColors.textPrimary,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          _torchOn ? 'On' : 'Off',
                                          style: ObsidianTypography.sans(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: ObsidianColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Gallery button (top-right)
                            Positioned(
                              top: 12,
                              right: 12,
                              child: Material(
                                color: ObsidianColors.canvas.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _showGalleryNotice,
                                  child: Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: ObsidianColors.outline,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.photo_library_outlined,
                                      size: 18,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Instructional label pill
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfacePrimary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ObsidianColors.outlineSubtle),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.qr_code_2_rounded,
                              size: 16,
                              color: ObsidianColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _isBulkMode
                                    ? 'Bulk mode active — scans queue below'
                                    : 'Align the barcode or QR code within the frame',
                                style: ObsidianTypography.sans(
                                  fontSize: 12.5,
                                  color: ObsidianColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Primary sage CTA button
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          _isProcessing = false;
                          _lastDetectedCode = null;
                          _syncCameraState();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              duration: Duration(milliseconds: 900),
                              content: Text('Scanner active — point at a code.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.center_focus_weak_rounded, size: 20),
                        label: const Text('Scan Component'),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Secondary actions row
                    Row(
                      children: [
                        Expanded(
                          child: _secondaryPill(
                            icon: Icons.keyboard_outlined,
                            label: 'Enter SKU manually',
                            onTap: () => _setMode(manual: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _secondaryPill(
                            icon: Icons.layers_outlined,
                            label: _isBulkMode
                                ? 'Bulk (${_bulkCodes.length})'
                                : 'Bulk Scan',
                            isActive: _isBulkMode,
                            onTap: () => setState(() => _isBulkMode = !_isBulkMode),
                          ),
                        ),
                      ],
                    ),

                    if (_isBulkMode && _bulkCodes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ObsidianColors.surfacePrimary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: ObsidianColors.sageBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Bulk Queue (${_bulkCodes.length})',
                                  style: ObsidianTypography.sans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.sage,
                                  ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _bulkCodes.clear()),
                                  child: const Text('Clear'),
                                ),
                              ],
                            ),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _bulkCodes.map((code) {
                                final comp = inventory.getComponentBySku(code);
                                return InputChip(
                                  label: Text(
                                    comp?.name ?? code,
                                    style: ObsidianTypography.mono(
                                      fontSize: 11,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                  onPressed: comp != null
                                      ? () =>
                                          context.push('/component/${comp.id}')
                                      : null,
                                  onDeleted: () =>
                                      setState(() => _bulkCodes.remove(code)),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else ...[
                    // Manual SKU Entry Mode
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfacePrimary,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: ObsidianColors.outline),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Manual SKU Lookup',
                            style: ObsidianTypography.sans(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Type a component SKU or barcode identifier to open its record.',
                            style: ObsidianTypography.sans(
                              fontSize: 12.5,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _manualController,
                            autofocus: true,
                            textInputAction: TextInputAction.search,
                            style: ObsidianTypography.mono(
                              fontSize: 14,
                              color: ObsidianColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'e.g. MCU-ESP32-32D',
                              prefixIcon: Icon(Icons.search_rounded),
                            ),
                            onSubmitted: (v) =>
                                _handleBarcode(v, isManual: true),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 48,
                            child: ElevatedButton.icon(
                              onPressed: () => _handleBarcode(
                                _manualController.text,
                                isManual: true,
                              ),
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: const Text('Find Component'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Recent Scans Section (live persisted history)
                  Row(
                    children: [
                      Text(
                        'Recent Scans',
                        style: ObsidianTypography.sans(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w600,
                          color: ObsidianColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (history.length > 3)
                        InkWell(
                          onTap: () =>
                              _showAllHistorySheet(context, history, inventory),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'See All',
                                  style: ObsidianTypography.sans(
                                    fontSize: 13,
                                    color: ObsidianColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 15,
                                  color: ObsidianColors.textSecondary,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (history.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfacePrimary,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: ObsidianColors.outlineSubtle),
                      ),
                      child: Text(
                        'No scans recorded yet. Scanned barcodes and manual SKU lookups appear here.',
                        style: ObsidianTypography.sans(
                          fontSize: 12.5,
                          color: ObsidianColors.textMuted,
                        ),
                      ),
                    )
                  else
                    for (final entry in history.take(3)) ...[
                      _buildRecentScanRow(
                        context,
                        entry: entry,
                        component: entry.componentId != null
                            ? inventory.getComponentById(entry.componentId!)
                            : inventory.getComponentBySku(entry.code),
                      ),
                      const SizedBox(height: 8),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentTab({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: selected ? ObsidianColors.sageTint : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: selected
                  ? Border.all(color: ObsidianColors.sageBorder, width: 1)
                  : null,
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? ObsidianColors.textPrimary
                      : ObsidianColors.textSecondary,
                ),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: ObsidianTypography.sans(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? ObsidianColors.textPrimary
                        : ObsidianColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _secondaryPill({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Material(
      color: isActive ? ObsidianColors.sageTint : ObsidianColors.surfacePrimary,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isActive
                  ? ObsidianColors.sageBorder
                  : ObsidianColors.outline,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive
                    ? ObsidianColors.sage
                    : ObsidianColors.textPrimary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isActive
                        ? ObsidianColors.sage
                        : ObsidianColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentScanRow(
    BuildContext context, {
    required ScanHistoryEntry entry,
    required HardwareComponent? component,
    VoidCallback? onTapOverride,
  }) {
    return Material(
      color: ObsidianColors.surfacePrimary,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTapOverride ??
            () {
              if (component != null) {
                context.push('/component/${component.id}');
              } else {
                _manualController.text = entry.code;
                _setMode(manual: true);
              }
            },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ObsidianColors.outlineSubtle),
          ),
          child: Row(
            children: [
              if (component != null)
                HardwareIllustration(component: component, size: 46)
              else
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: ObsidianColors.amberTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: ObsidianColors.amber.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.help_outline_rounded,
                    color: ObsidianColors.amber,
                    size: 21,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            component?.name ?? entry.code,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.sans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                        ),
                        if (component == null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: ObsidianColors.amberTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Unknown',
                              style: ObsidianTypography.mono(
                                fontSize: 9,
                                color: ObsidianColors.amber,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.isManual
                          ? '${component?.sku ?? entry.code} · Manual'
                          : component?.sku ?? entry.code,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ObsidianTypography.mono(
                        fontSize: 11,
                        color: component != null
                            ? ObsidianColors.textMuted
                            : ObsidianColors.amber.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
              if (component != null) ...[
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      AppTypography.formatLocation(component.physicalLocation),
                      style: ObsidianTypography.mono(
                        fontSize: 10.5,
                        color: ObsidianColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${component.availableQuantity} / ${component.totalQuantity} avail',
                      style: ObsidianTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: component.availableQuantity > 0
                            ? ObsidianColors.textPrimary
                            : ObsidianColors.coral,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: ObsidianColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraUnavailable() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          radius: 0.9,
          colors: [
            Color(0xFF28231F),
            Color(0xFF171412),
          ],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.videocam_off_outlined,
                color: ObsidianColors.textMuted,
                size: 38,
              ),
              const SizedBox(height: 10),
              Text(
                'Live camera preview unavailable',
                textAlign: TextAlign.center,
                style: ObsidianTypography.sans(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ObsidianColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Grant camera permission on a device, or switch to Manual Entry.',
                textAlign: TextAlign.center,
                style: ObsidianTypography.sans(
                  fontSize: 12,
                  color: ObsidianColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanReticlePainter extends CustomPainter {
  final double lineProgress;
  final bool animate;
  final bool showBeam;

  _ScanReticlePainter({
    required this.lineProgress,
    required Listenable animation,
    required this.animate,
    this.showBeam = true,
  }) : super(repaint: animate ? animation : null);

  @override
  void paint(Canvas canvas, Size size) {
    final rw = size.width * 0.62;
    final rh = size.height * 0.56;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: rw,
      height: rh,
    );

    // Subtle outer scrim
    final scrim = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(18))),
    );
    canvas.drawPath(
      scrim,
      Paint()..color = const Color(0xFF0E0C0B).withValues(alpha: 0.42),
    );

    // Restrained sage corner brackets
    final paint = Paint()
      ..color = ObsidianColors.sage
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    const len = 26.0;
    const r = 16.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.top + len)
        ..lineTo(rect.left, rect.top + r)
        ..arcToPoint(Offset(rect.left + r, rect.top), radius: const Radius.circular(r))
        ..lineTo(rect.left + len, rect.top),
      paint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.top)
        ..lineTo(rect.right - r, rect.top)
        ..arcToPoint(Offset(rect.right, rect.top + r), radius: const Radius.circular(r))
        ..lineTo(rect.right, rect.top + len),
      paint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(rect.left, rect.bottom - len)
        ..lineTo(rect.left, rect.bottom - r)
        ..arcToPoint(
          Offset(rect.left + r, rect.bottom),
          radius: const Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(rect.left + len, rect.bottom),
      paint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - len, rect.bottom)
        ..lineTo(rect.right - r, rect.bottom)
        ..arcToPoint(
          Offset(rect.right, rect.bottom - r),
          radius: const Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(rect.right, rect.bottom - len),
      paint,
    );

    // Lightweight sage horizontal scan beam (hidden when camera unavailable)
    if (!showBeam) return;
    final ly = rect.top + 18 + (rect.height - 36) * lineProgress;
    final beam = Rect.fromLTWH(rect.left - 8, ly - 10, rect.width + 16, 20);
    canvas.drawRect(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ObsidianColors.sage.withValues(alpha: 0.0),
            ObsidianColors.sage.withValues(alpha: 0.25),
            ObsidianColors.sage.withValues(alpha: 0.0),
          ],
        ).createShader(beam),
    );
    canvas.drawLine(
      Offset(rect.left - 4, ly),
      Offset(rect.right + 4, ly),
      Paint()
        ..color = ObsidianColors.sageBright.withValues(alpha: 0.85)
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanReticlePainter old) =>
      old.lineProgress != lineProgress ||
      old.animate != animate ||
      old.showBeam != showBeam;
}
