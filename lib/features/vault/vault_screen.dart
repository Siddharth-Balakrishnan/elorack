import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_doodles.dart';
import '../../core/widgets/studio_header.dart';
import '../../models/hardware_component.dart';
import '../../models/workbench_layout.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../widgets/low_stock_sheet.dart';
import '../../widgets/quick_add_sheet.dart';
import 'canvas/canvas_toolbar.dart';
import 'canvas/connection_painter.dart';
import 'canvas/minimap.dart';
import 'canvas/workbench_geometry.dart';
import 'widgets/annotation_editor_sheet.dart';
import 'widgets/vault_nodes.dart';
import 'widgets/workbench_annotation_widget.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen>
    with SingleTickerProviderStateMixin {
  final TransformationController _txController = TransformationController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  late final AnimationController _animController;
  Animation<Matrix4>? _matrixAnimation;

  Size _viewportSize = const Size(390, 560);
  double _currentScale = 0.62;
  CanvasLod _lod = CanvasLod.normal;
  bool _initialFitDone = false;

  bool _isArrangeMode = false;
  String? _selectedComponentId;
  String? _selectedProjectId;
  String? _highlightedComponentId;

  // Live drag offsets (in world coords) while dragging in Arrange mode
  final Map<String, Offset> _rackDragDeltas = {};
  final Map<String, Offset> _projDragDeltas = {};
  final Map<String, Offset> _noteDragDeltas = {};

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addListener(() {
        if (_matrixAnimation != null) {
          _txController.value = _matrixAnimation!.value;
        }
      });
    _txController.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _txController.removeListener(_onTransformChanged);
    _txController.dispose();
    _animController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final scale = _txController.value.getMaxScaleOnAxis();
    if ((scale - _currentScale).abs() > 0.015) {
      CanvasLod nextLod = _lod;
      // Hysteresis thresholds to prevent LOD flickering
      if (scale < 0.46) {
        nextLod = CanvasLod.overview;
      } else if (scale > 0.52 && scale < 1.12) {
        nextLod = CanvasLod.normal;
      } else if (scale > 1.22) {
        nextLod = CanvasLod.detailed;
      }
      setState(() {
        _currentScale = scale;
        _lod = nextLod;
      });
    } else {
      // Notify minimap via cheap rebuild only when panning noticeably
      if (mounted) setState(() {});
    }
  }

  void _animateToMatrix(Matrix4 target) {
    _matrixAnimation = Matrix4Tween(
      begin: _txController.value.clone(),
      end: target,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  void _setInitialFit(Size worldSize, Map<String, Rect> rackRects) {
    if (_initialFitDone || _viewportSize.width <= 0) return;
    _initialFitDone = true;
    // Frame Rack A, Rack B, Rack C, Rack D & Smart Garden cleanly clear of toolbar
    final scale = (_viewportSize.width / 710.0).clamp(0.54, 0.82);
    const tx = 8.0;
    const ty = -4.0;
    final m = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    _txController.removeListener(_onTransformChanged);
    _txController.value = m;
    _txController.addListener(_onTransformChanged);
    _currentScale = scale;
  }

  void _fitToView(Size worldSize, Map<String, Rect> rackRects,
      Map<String, Rect> projectRects) {
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    for (final r in [...rackRects.values, ...projectRects.values]) {
      minX = math.min(minX, r.left);
      minY = math.min(minY, r.top);
      maxX = math.max(maxX, r.right);
      maxY = math.max(maxY, r.bottom);
    }
    if (!minX.isFinite) {
      minX = 0;
      minY = 0;
      maxX = worldSize.width;
      maxY = worldSize.height;
    }

    const pad = 28.0;
    final contentW = (maxX - minX) + pad * 2;
    final contentH = (maxY - minY) + pad * 2;
    final usableH = math.max(200.0, _viewportSize.height - 96);
    final scale = math
        .min(_viewportSize.width / contentW, usableH / contentH)
        .clamp(0.38, 1.4);

    final cx = (minX + maxX) / 2;
    final cy = (minY + maxY) / 2;
    final tx = _viewportSize.width / 2 - cx * scale;
    final ty = usableH / 2 - cy * scale;

    final target = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    _animateToMatrix(target);
  }

  void _zoomBy(double factor) {
    final cur = _txController.value;
    final curScale = cur.getMaxScaleOnAxis();
    final nextScale = (curScale * factor).clamp(0.35, 2.2);
    final ratio = nextScale / curScale;

    final focal = Offset(_viewportSize.width / 2, _viewportSize.height * 0.42);
    final tx = cur.storage[12];
    final ty = cur.storage[13];
    final worldX = (focal.dx - tx) / curScale;
    final worldY = (focal.dy - ty) / curScale;
    final newTx = focal.dx - worldX * nextScale;
    final newTy = focal.dy - worldY * nextScale;

    if ((ratio - 1.0).abs() < 0.001) return;
    final target = Matrix4.identity()
      ..translateByDouble(newTx, newTy, 0, 1)
      ..scaleByDouble(nextScale, nextScale, 1, 1);
    _animateToMatrix(target);
  }

  void _panToWorldCenter(Offset worldCenter, {double? scale}) {
    final targetScale =
        (scale ?? _txController.value.getMaxScaleOnAxis()).clamp(0.35, 2.2);
    final tx = _viewportSize.width / 2 - worldCenter.dx * targetScale;
    final ty = (_viewportSize.height * 0.44) - worldCenter.dy * targetScale;
    final m = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(targetScale, targetScale, 1, 1);
    _animateToMatrix(m);
  }

  Rect _viewportInWorld() {
    final m = _txController.value;
    final inv = Matrix4.tryInvert(m);
    if (inv == null) return Rect.fromLTWH(0, 0, _viewportSize.width, _viewportSize.height);
    final tl = MatrixUtils.transformPoint(inv, Offset.zero);
    final br = MatrixUtils.transformPoint(
      inv,
      Offset(_viewportSize.width, _viewportSize.height),
    );
    return Rect.fromPoints(tl, br);
  }

  void _focusComponent(HardwareComponent comp, Map<String, Rect> compRects) {
    final rect = compRects[comp.id];
    if (rect == null) return;
    _panToWorldCenter(rect.center, scale: 0.96);
    setState(() {
      _highlightedComponentId = comp.id;
      _selectedComponentId = comp.id;
      _selectedProjectId = null;
      _searchController.clear();
      _searchFocusNode.unfocus();
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightedComponentId == comp.id) {
        setState(() => _highlightedComponentId = null);
      }
    });
  }

  void _showComponentActionsSheet(
    BuildContext context,
    HardwareComponent comp,
    Rect? compRect,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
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
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                    HardwareIllustration(component: comp, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            comp.name,
                            style: ObsidianTypography.sans(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          Text(
                            '${comp.sku} · ${comp.availableQuantity}/${comp.totalQuantity} avail',
                            style: ObsidianTypography.mono(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: ObsidianColors.outlineSubtle),
                _sheetAction(
                  icon: Icons.open_in_new_rounded,
                  label: 'View Details',
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/component/${comp.id}');
                  },
                ),
                _sheetAction(
                  icon: Icons.output_rounded,
                  label: 'Checkout to Project',
                  onTap: comp.availableQuantity > 0
                      ? () {
                          Navigator.pop(ctx);
                          context.push('/checkout?componentId=${comp.id}');
                        }
                      : null,
                ),
                _sheetAction(
                  icon: Icons.add_box_outlined,
                  label: 'Quick Restock (+5)',
                  onTap: () async {
                    Navigator.pop(ctx);
                    await context
                        .read<InventoryProvider>()
                        .restockComponent(comp.id, 5, note: 'Quick restock from Vault');
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Restocked 5 units of ${comp.name}.')),
                      );
                    }
                  },
                ),
                _sheetAction(
                  icon: Icons.edit_outlined,
                  label: 'Edit Component',
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/component/${comp.id}/edit');
                  },
                ),
                _sheetAction(
                  icon: Icons.sticky_note_2_outlined,
                  label: 'Add Workbench Note',
                  onTap: () {
                    Navigator.pop(ctx);
                    final anchor = compRect != null
                        ? Offset(compRect.right - 20, compRect.top - 12)
                        : const Offset(220, 220);
                    AnnotationEditorSheet.show(
                      context,
                      defaultPosition: anchor,
                      initialAttachType: AnnotationAttachmentType.component,
                      initialAttachId: comp.id,
                    );
                  },
                ),
                _sheetAction(
                  icon: Icons.hub_outlined,
                  label: 'Highlight Connections',
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _selectedComponentId = comp.id;
                      _selectedProjectId = null;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetAction({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
  }) {
    return ListTile(
      dense: true,
      enabled: onTap != null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      leading: Icon(
        icon,
        size: 20,
        color: onTap != null
            ? ObsidianColors.textPrimary
            : ObsidianColors.textMuted,
      ),
      title: Text(
        label,
        style: ObsidianTypography.sans(
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
          color: onTap != null
              ? ObsidianColors.textPrimary
              : ObsidianColors.textMuted,
        ),
      ),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final projectProvider = context.watch<ProjectProvider>();
    final settings = context.watch<SettingsProvider>();
    final workbench = context.watch<WorkbenchProvider>();

    final components = inventory.components;
    final projects = projectProvider.projects;
    final lowStockCount = inventory.lowStockComponents.length;

    // Group real inventory components by physical rack
    final byRack = WorkbenchGeometry.groupByRack(components);
    final rawRacks = workbench.resolveRacksForComponents(components);
    final racks = rawRacks.map((r) {
      final delta = _rackDragDeltas[r.rackId];
      return delta == null ? r : r.copyWith(x: r.x + delta.dx, y: r.y + delta.dy);
    }).toList();

    final rackRects = <String, Rect>{};
    final compRects = <String, Rect>{};
    for (final rack in racks) {
      final members = byRack[rack.rackId] ?? const [];
      rackRects[rack.rackId] =
          WorkbenchGeometry.computeRackRect(rack, members.length);
      for (var i = 0; i < members.length; i++) {
        compRects[members[i].id] = WorkbenchGeometry.computeComponentRect(rack, i);
      }
    }

    // Active project nodes (any project with allocations or already placed)
    final visibleProjects = projects
        .where((p) => p.allocations.any((a) => a.quantity > 0))
        .toList();
    final rawProjNodes = workbench.resolveProjectNodes(visibleProjects);
    final projectRects = <String, Rect>{};
    for (final p in visibleProjects) {
      final base = rawProjNodes[p.id]!;
      final delta = _projDragDeltas[p.id];
      final moved = delta == null
          ? base
          : base.copyWith(x: base.x + delta.dx, y: base.y + delta.dy);
      projectRects[p.id] = WorkbenchGeometry.computeProjectRect(moved);
    }

    final liveAnnotations = workbench.annotations.map((a) {
      final d = _noteDragDeltas[a.id];
      return d == null ? a : a.copyWith(x: a.x + d.dx, y: a.y + d.dy);
    }).toList();

    final edges = WorkbenchGeometry.buildAllocationEdges(
      projects: visibleProjects,
      componentRects: compRects,
      projectRects: projectRects,
    );

    final worldSize = WorkbenchGeometry.computeWorldSize(
      rackRects: rackRects,
      projectRects: projectRects,
      annotations: liveAnnotations,
    );

    // Honor pending focus requests from Search / Project Profile / Component Details
    if (workbench.pendingFocusComponentId != null) {
      final focusId = workbench.pendingFocusComponentId!;
      workbench.clearFocusRequest();
      final comp = inventory.getComponentById(focusId);
      if (comp != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusComponent(comp, compRects);
        });
      }
    } else if (workbench.pendingFocusProjectId != null) {
      final focusPid = workbench.pendingFocusProjectId!;
      workbench.clearFocusRequest();
      final pRect = projectRects[focusPid];
      if (pRect != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _panToWorldCenter(pRect.center, scale: 0.92);
            setState(() {
              _selectedProjectId = focusPid;
              _selectedComponentId = null;
            });
          }
        });
      }
    }

    // Search matching across name, SKU, category, bin, shelf, rack, tags, subtitle, project names
    final query = _searchController.text.trim().toLowerCase();
    final searchMatches = query.isEmpty
        ? const <HardwareComponent>[]
        : components.where((c) {
            final allocProjectNames = projects
                .where((p) => p.allocations.any((a) => a.componentId == c.id))
                .map((p) => p.name.toLowerCase());
            return c.name.toLowerCase().contains(query) ||
                c.sku.toLowerCase().contains(query) ||
                c.subtitle.toLowerCase().contains(query) ||
                c.category.label.toLowerCase().contains(query) ||
                c.physicalLocation.toLowerCase().contains(query) ||
                c.effectiveRackId.toLowerCase().contains(query) ||
                c.tags.any((t) => t.toLowerCase().contains(query)) ||
                allocProjectNames.any((n) => n.contains(query));
          }).toList();

    return StudioBackground(
      showDotGrid: false,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Shared Header
            StudioHeader(
              hasAlertDot: lowStockCount > 0 && settings.lowStockAlerts,
              onNotificationsTap: () => LowStockSheet.show(context),
              onQuickAddTap: () => QuickAddSheet.show(
                context,
                onAddComponent: () => context.push('/component/new'),
                onAddProject: () => context.push('/project/new'),
              ),
            ),

            // Large Vault Title + Supporting Line
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ObsidianTokens.pagePaddingH,
                4,
                ObsidianTokens.pagePaddingH,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Vault',
                    style: ObsidianTypography.sans(
                      fontSize: 40,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.textPrimary,
                      letterSpacing: -1.1,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your hardware workbench',
                    style: ObsidianTypography.sans(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: ObsidianColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Live inventory summary row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _summaryMetric(
                          icon: Icons.layers_outlined,
                          value: '${inventory.totalAssetsCount}',
                          label: 'units',
                        ),
                        _summaryPipe(),
                        _summaryMetric(
                          icon: Icons.view_in_ar_outlined,
                          value: '${inventory.distinctRackCount}',
                          label: inventory.distinctRackCount == 1
                              ? 'rack'
                              : 'racks',
                        ),
                        _summaryPipe(),
                        InkWell(
                          onTap: () => LowStockSheet.show(context),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: _summaryMetric(
                              icon: Icons.warning_amber_rounded,
                              iconColor: lowStockCount > 0
                                  ? ObsidianColors.amber
                                  : ObsidianColors.sage,
                              value: '$lowStockCount',
                              label: 'low stock',
                              valueColor: lowStockCount > 0
                                  ? ObsidianColors.textPrimary
                                  : ObsidianColors.sage,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Search field with scanner shortcut
                  TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (val) {
                      if (searchMatches.length == 1) {
                        _focusComponent(searchMatches.first, compRects);
                      } else if (val.trim().isNotEmpty) {
                        context.push('/search?q=${Uri.encodeComponent(val.trim())}');
                      }
                    },
                    style: ObsidianTypography.sans(
                      fontSize: 14,
                      color: ObsidianColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      fillColor: ObsidianColors.surfaceSecondary.withValues(alpha: 0.92),
                      hintText: 'Search parts, SKU, bin or project...',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 21,
                        color: ObsidianColors.textMuted,
                      ),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 19,
                                color: ObsidianColors.textSecondary,
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _highlightedComponentId = null);
                              },
                            )
                          : IconButton(
                              tooltip: 'Scan Barcode / QR',
                              icon: const Icon(
                                Icons.center_focus_weak_rounded,
                                size: 21,
                                color: ObsidianColors.textSecondary,
                              ),
                              onPressed: () => context.go('/scan'),
                            ),
                    ),
                  ),
                ],
              ),
            ),

            // Infinite Spatial Workbench Canvas Viewport
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewportSize = constraints.biggest;
                  _setInitialFit(worldSize, rackRects);

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      // Warm dark dot-grid background locked in screen space with world parallax offset
                      RepaintBoundary(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: DotGridPainter(
                              spacing: (24 * _currentScale).clamp(14.0, 38.0),
                              dotRadius: 1.0,
                              offset: Offset(
                                _txController.value.storage[12],
                                _txController.value.storage[13],
                              ),
                              color: ObsidianColors.dotGrid.withValues(alpha: 0.34),
                            ),
                          ),
                        ),
                      ),

                      // Main pannable & zoomable world-coordinate canvas
                      GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () {
                          if (_selectedComponentId != null ||
                              _selectedProjectId != null) {
                            setState(() {
                              _selectedComponentId = null;
                              _selectedProjectId = null;
                            });
                          }
                        },
                        child: InteractiveViewer(
                          transformationController: _txController,
                          constrained: false,
                          boundaryMargin: const EdgeInsets.all(240),
                          minScale: 0.35,
                          maxScale: 2.2,
                          panEnabled: !_isArrangeMode,
                          scaleEnabled: true,
                          child: SizedBox(
                            width: worldSize.width,
                            height: worldSize.height,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // Layer 1: Subtle world-space maker doodles
                                const Positioned(
                                  left: 292,
                                  top: 24,
                                  child: SmilingChipDoodle(size: 62, rotation: 0.25),
                                ),
                                Positioned(
                                  left: 16,
                                  top: worldSize.height - 160,
                                  child: const CoffeeRingMark(size: 86, opacity: 0.45),
                                ),
                                Positioned(
                                  left: 112,
                                  top: worldSize.height - 122,
                                  child: const MakerEasterEggText(
                                    text: '0 magic smoke ♡',
                                    rotation: -0.06,
                                    fontSize: 20,
                                  ),
                                ),

                                // Layer 2: Rack surface regions + component nodes
                                for (final rack in racks)
                                  Positioned(
                                    left: rack.x,
                                    top: rack.y,
                                    child: _isArrangeMode
                                        ? GestureDetector(
                                            onPanUpdate: (d) {
                                              final prev =
                                                  _rackDragDeltas[rack.rackId] ??
                                                      Offset.zero;
                                              setState(() {
                                                _rackDragDeltas[rack.rackId] =
                                                    prev + d.delta;
                                              });
                                            },
                                            onPanEnd: (_) async {
                                              final delta =
                                                  _rackDragDeltas.remove(rack.rackId);
                                              if (delta != null) {
                                                await workbench.moveRack(
                                                  rack.rackId,
                                                  rack.x,
                                                  rack.y,
                                                );
                                              }
                                            },
                                            child: VaultRackRegion(
                                              rack: rack,
                                              components:
                                                  byRack[rack.rackId] ?? const [],
                                              lod: _lod,
                                              isArrangeMode: true,
                                              highlightedComponentId:
                                                  _highlightedComponentId,
                                              selectedComponentId:
                                                  _selectedComponentId,
                                              onComponentTap: (c) =>
                                                  context.push('/component/${c.id}'),
                                              onComponentLongPress: (c) =>
                                                  _showComponentActionsSheet(
                                                context,
                                                c,
                                                compRects[c.id],
                                              ),
                                            ),
                                          )
                                        : VaultRackRegion(
                                            rack: rack,
                                            components:
                                                byRack[rack.rackId] ?? const [],
                                            lod: _lod,
                                            isArrangeMode: false,
                                            highlightedComponentId:
                                                _highlightedComponentId,
                                            selectedComponentId:
                                                _selectedComponentId,
                                            onComponentTap: (c) =>
                                                context.push('/component/${c.id}'),
                                            onComponentLongPress: (c) =>
                                                _showComponentActionsSheet(
                                              context,
                                              c,
                                              compRects[c.id],
                                            ),
                                          ),
                                  ),

                                // Layer 3: Live Bézier allocation splines & annotation attachment curves
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        painter: WorkbenchConnectionPainter(
                                          edges: edges,
                                          annotations: liveAnnotations,
                                          componentRects: compRects,
                                          rackRects: rackRects,
                                          projectRects: projectRects,
                                          showProjectConnections:
                                              settings.showConnections,
                                          selectedComponentId:
                                              _selectedComponentId,
                                          selectedProjectId: _selectedProjectId,
                                          zoomScale: _currentScale,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Layer 4: Project allocation nodes
                                for (final p in visibleProjects)
                                  if (projectRects.containsKey(p.id))
                                    Positioned(
                                      left: projectRects[p.id]!.left,
                                      top: projectRects[p.id]!.top,
                                      child: _isArrangeMode
                                          ? GestureDetector(
                                              onPanUpdate: (d) {
                                                final prev =
                                                    _projDragDeltas[p.id] ??
                                                        Offset.zero;
                                                setState(() {
                                                  _projDragDeltas[p.id] =
                                                      prev + d.delta;
                                                });
                                              },
                                              onPanEnd: (_) async {
                                                final delta =
                                                    _projDragDeltas.remove(p.id);
                                                if (delta != null) {
                                                  final r = projectRects[p.id]!;
                                                  await workbench
                                                      .moveProjectNode(
                                                    p.id,
                                                    r.left,
                                                    r.top,
                                                  );
                                                }
                                              },
                                              child: VaultProjectNode(
                                                project: p,
                                                isSelected:
                                                    p.id == _selectedProjectId,
                                                isArrangeMode: true,
                                                onTap: () => context
                                                    .push('/project/${p.id}'),
                                              ),
                                            )
                                          : VaultProjectNode(
                                              project: p,
                                              isSelected:
                                                  p.id == _selectedProjectId,
                                              onTap: () => context
                                                  .push('/project/${p.id}'),
                                              onLongPress: () => setState(() {
                                                _selectedProjectId = p.id;
                                                _selectedComponentId = null;
                                              }),
                                            ),
                                    ),

                                // Layer 5: Persistent workbench annotations
                                for (final note in liveAnnotations)
                                  Positioned(
                                    left: note.x,
                                    top: note.y,
                                    child: _isArrangeMode
                                        ? GestureDetector(
                                            onPanUpdate: (d) {
                                              final prev =
                                                  _noteDragDeltas[note.id] ??
                                                      Offset.zero;
                                              setState(() {
                                                _noteDragDeltas[note.id] =
                                                    prev + d.delta;
                                              });
                                            },
                                            onPanEnd: (_) async {
                                              final delta = _noteDragDeltas
                                                  .remove(note.id);
                                              if (delta != null) {
                                                await workbench.moveAnnotation(
                                                  note.id,
                                                  note.x,
                                                  note.y,
                                                );
                                              }
                                            },
                                            child: WorkbenchAnnotationWidget(
                                              annotation: note,
                                              isArrangeMode: true,
                                              onTap: () =>
                                                  AnnotationEditorSheet.show(
                                                context,
                                                existing: note,
                                              ),
                                            ),
                                          )
                                        : WorkbenchAnnotationWidget(
                                            annotation: note,
                                            isArrangeMode: false,
                                            onTap: () =>
                                                AnnotationEditorSheet.show(
                                              context,
                                              existing: note,
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Arrange Mode indicator banner
                      if (_isArrangeMode)
                        Positioned(
                          top: 10,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: ObsidianColors.sandTint
                                  .withValues(alpha: 0.96),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: ObsidianColors.sandBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.open_with_rounded,
                                  size: 14,
                                  color: ObsidianColors.sand,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Arrange Mode',
                                  style: ObsidianTypography.sans(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.sand,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => AnnotationEditorSheet.show(
                                    context,
                                    defaultPosition:
                                        _viewportInWorld().center -
                                            const Offset(60, 40),
                                  ),
                                  child: Text(
                                    '+ Note',
                                    style: ObsidianTypography.sans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Screen-space Minimap (top-right)
                      Positioned(
                        top: 8,
                        right: 16,
                        child: WorkbenchMinimap(
                          worldSize: worldSize,
                          viewportInWorld: _viewportInWorld(),
                          rackRects: rackRects,
                          projectRects: projectRects,
                          onPanToWorldCenter: (pt) => _panToWorldCenter(pt),
                          onFitToView: () =>
                              _fitToView(worldSize, rackRects, projectRects),
                        ),
                      ),

                      // Screen-space Vertical Canvas Toolbar (lower-right above nav dock)
                      Positioned(
                        right: 14,
                        bottom: ObsidianTokens.dockClearance,
                        child: CanvasToolbar(
                          isArrangeMode: _isArrangeMode,
                          showConnections: settings.showConnections,
                          onToggleArrangeMode: () => setState(
                            () => _isArrangeMode = !_isArrangeMode,
                          ),
                          onZoomIn: () => _zoomBy(1.22),
                          onZoomOut: () => _zoomBy(1 / 1.22),
                          onFitToView: () =>
                              _fitToView(worldSize, rackRects, projectRects),
                          onToggleConnections: () => settings
                              .setShowConnections(!settings.showConnections),
                        ),
                      ),

                      // Empty-vault helpful state
                      if (components.isEmpty)
                        Center(
                          child: Container(
                            margin: const EdgeInsets.all(32),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfacePrimary,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: ObsidianColors.outline),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 42,
                                  color: ObsidianColors.sand,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Your workbench is empty',
                                  style: ObsidianTypography.sans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add your first component to begin organizing racks and allocations.',
                                  textAlign: TextAlign.center,
                                  style: ObsidianTypography.sans(
                                    fontSize: 13,
                                    color: ObsidianColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: () =>
                                      context.push('/component/new'),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add Component'),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Live search overlay dropdown
                      if (query.isNotEmpty)
                        Positioned(
                          top: 4,
                          left: 16,
                          right: 16,
                          child: Container(
                            constraints: const BoxConstraints(maxHeight: 280),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfacePrimary
                                  .withValues(alpha: 0.98),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: ObsidianColors.outline),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  blurRadius: 18,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: searchMatches.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: Text(
                                      'No matching components for "$query"',
                                      textAlign: TextAlign.center,
                                      style: ObsidianTypography.sans(
                                        fontSize: 13,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.all(8),
                                    itemCount: searchMatches.length + 1,
                                    separatorBuilder: (_, _) => const Divider(
                                      height: 1,
                                      color: ObsidianColors.outlineSubtle,
                                    ),
                                    itemBuilder: (ctx, i) {
                                      if (i == searchMatches.length) {
                                        return TextButton.icon(
                                          onPressed: () => context.push(
                                            '/search?q=${Uri.encodeComponent(query)}',
                                          ),
                                          icon: const Icon(
                                            Icons.list_rounded,
                                            size: 16,
                                          ),
                                          label: Text(
                                            'Open full list (${searchMatches.length})',
                                          ),
                                        );
                                      }
                                      final comp = searchMatches[i];
                                      return ListTile(
                                        dense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 2,
                                        ),
                                        leading: HardwareIllustration(
                                          component: comp,
                                          size: 38,
                                        ),
                                        title: Text(
                                          comp.name,
                                          style: ObsidianTypography.sans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: ObsidianColors.textPrimary,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${comp.sku} · ${AppTypography.formatLocation(comp.physicalLocation)}',
                                          style: ObsidianTypography.mono(
                                            fontSize: 11,
                                          ),
                                        ),
                                        trailing: const Icon(
                                          Icons.my_location_rounded,
                                          size: 17,
                                          color: ObsidianColors.sand,
                                        ),
                                        onTap: () =>
                                            _focusComponent(comp, compRects),
                                      );
                                    },
                                  ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryMetric({
    required IconData icon,
    required String value,
    required String label,
    Color iconColor = ObsidianColors.textSecondary,
    Color valueColor = ObsidianColors.textPrimary,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: iconColor),
        const SizedBox(width: 6),
        Text(
          value,
          style: ObsidianTypography.sans(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ).copyWith(fontFeatures: ObsidianTypography.tabularFeatures),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: ObsidianTypography.sans(
            fontSize: 13,
            color: ObsidianColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _summaryPipe() => Container(
        width: 1,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
      );
}
