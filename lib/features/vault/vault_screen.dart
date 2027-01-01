import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_doodles.dart';
import '../../core/widgets/studio_feedback.dart';
import '../../models/hardware_component.dart';
import '../../models/hardware_project.dart';
import '../../models/purchase_order.dart';
import '../../models/workbench_layout.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../widgets/low_stock_sheet.dart';
import '../../widgets/quick_add_sheet.dart';
import '../../widgets/rack_management_sheet.dart';
import 'canvas/canvas_toolbar.dart';
import 'canvas/connection_painter.dart';
import 'canvas/minimap.dart';
import 'canvas/workbench_layout_engine.dart';
import 'widgets/annotation_editor_sheet.dart';
import 'widgets/vault_filter_sheet.dart';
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
  double _currentScale = 0.72;
  CanvasLod _lod = CanvasLod.normal;
  bool _initialFitDone = false;

  bool _isArrangeMode = false;
  bool _isToolbarExpanded = false;
  bool _isDraggingNode = false;
  Offset? _frozenWorldOrigin;
  VaultFilterState _filter = VaultFilterState.empty;

  String? _selectedComponentId;
  String? _selectedProjectId;
  String? _highlightedComponentId;

  // Live drag offsets (in world coords) while dragging in Arrange mode
  final Map<String, Offset> _rackDragDeltas = {};
  final Map<String, Offset> _projDragDeltas = {};
  final Map<String, Offset> _noteDragDeltas = {};

  // Geometry-only layout cache (NEVER caches HardwareComponent/Project snapshots!)
  String? _cachedLayoutKey;
  ResolvedWorkbenchLayout? _cachedLayout;
  Offset _lastWorldOrigin = Offset.zero;

  ResolvedWorkbenchLayout _resolveLayout({
    required List<HardwareComponent> components,
    required List<HardwareProject> projects,
    required List<RackLayout> racks,
    required List<ProjectNodeLayout> projNodes,
    required List<WorkbenchAnnotation> notes,
    required List<PurchaseOrder> pendingOrders,
  }) {

    final sb = StringBuffer()
      ..write('c:')
      ..write(components.length);
    for (final c in components) {
      sb
        ..write('|')
        ..write(c.id)
        ..write('@')
        ..write(c.effectiveRackId);
    }
    sb
      ..write(';p:')
      ..write(projects.length);
    for (final p in projects) {
      sb
        ..write('|')
        ..write(p.id);
      for (final a in p.allocations) {
        if (a.quantity > 0) {
          sb
            ..write(':')
            ..write(a.componentId)
            ..write('=')
            ..write(a.quantity);
        }
      }
    }
    sb
      ..write(';r:')
      ..write(racks.length);
    for (final r in racks) {
      sb
        ..write('|')
        ..write(r.rackId)
        ..write(':')
        ..write(r.x.toStringAsFixed(1))
        ..write(',')
        ..write(r.y.toStringAsFixed(1))
        ..write(r.isPinned ? '!' : '');
    }
    sb
      ..write(';n:')
      ..write(projNodes.length);
    for (final n in projNodes) {
      sb
        ..write('|')
        ..write(n.projectId)
        ..write(':')
        ..write(n.x.toStringAsFixed(1))
        ..write(',')
        ..write(n.y.toStringAsFixed(1))
        ..write(n.isPinned ? '!' : '');
    }
    sb
      ..write(';a:')
      ..write(notes.length);
    for (final a in notes) {
      sb
        ..write('|')
        ..write(a.id)
        ..write(':')
        ..write(a.x.toStringAsFixed(1))
        ..write(',')
        ..write(a.y.toStringAsFixed(1))
        ..write(':')
        ..write(a.text);
    }
    sb
      ..write(';o:')
      ..write(pendingOrders.length);
    for (final o in pendingOrders) {
      sb
        ..write('|')
        ..write(o.id)
        ..write(':')
        ..write(o.status.name)
        ..write(':')
        ..write(o.expectedDeliveryDate?.millisecondsSinceEpoch ?? 0);
      for (final i in o.items) {
        sb
          ..write(':')
          ..write(i.componentId ?? '')
          ..write('=')
          ..write(i.outstandingQuantity);
      }
    }
    if (_rackDragDeltas.isNotEmpty) {
      sb.write(';rd:');
      for (final e in _rackDragDeltas.entries) {
        sb.write(
            '${e.key}:${e.value.dx.toStringAsFixed(1)},${e.value.dy.toStringAsFixed(1)}|');
      }
    }
    if (_projDragDeltas.isNotEmpty) {
      sb.write(';pd:');
      for (final e in _projDragDeltas.entries) {
        sb.write(
            '${e.key}:${e.value.dx.toStringAsFixed(1)},${e.value.dy.toStringAsFixed(1)}|');
      }
    }
    if (_noteDragDeltas.isNotEmpty) {
      sb.write(';nd:');
      for (final e in _noteDragDeltas.entries) {
        sb.write(
            '${e.key}:${e.value.dx.toStringAsFixed(1)},${e.value.dy.toStringAsFixed(1)}|');
      }
    }

    final key = sb.toString();
    if (_cachedLayout != null && _cachedLayoutKey == key) {
      return _cachedLayout!;
    }
    final next = WorkbenchLayoutEngine.compute(
      components: components,
      projects: projects,
      preferredRacks: racks,
      preferredProjectNodes: projNodes,
      userAnnotations: notes,
      pendingOrders: pendingOrders,
      rackDragDeltas: _rackDragDeltas,
      projectDragDeltas: _projDragDeltas,
      noteDragDeltas: _noteDragDeltas,
    );

    // During an active node drag, freeze worldOrigin and NEVER mutate
    // _txController mid-gesture so the dragged node tracks the finger smoothly.
    final bool isDragging = _isDraggingNode && _frozenWorldOrigin != null;
    final ResolvedWorkbenchLayout resolved = isDragging
        ? ResolvedWorkbenchLayout(
            racks: next.racks,
            componentIdsByRack: next.componentIdsByRack,
            rackRects: next.rackRects,
            componentRects: next.componentRects,
            projectRects: next.projectRects,
            pinnedProjectIds: next.pinnedProjectIds,
            pinnedRackIds: next.pinnedRackIds,
            annotations: next.annotations,
            procurementStickies: next.procurementStickies,
            edges: next.edges,
            worldOrigin: _frozenWorldOrigin!,
            worldSize: Size(
              math.max(next.worldSize.width, 1600),
              math.max(next.worldSize.height, 1600),
            ),
          )
        : next;

    // Only rebase & compensate viewport translation when NOT actively dragging
    if (!isDragging &&
        _initialFitDone &&
        _lastWorldOrigin != resolved.worldOrigin) {
      final delta = resolved.worldOrigin - _lastWorldOrigin;
      final cur = _txController.value;
      final scale = cur.getMaxScaleOnAxis();
      final shifted = cur.clone()
        ..storage[12] = cur.storage[12] + delta.dx * scale
        ..storage[13] = cur.storage[13] + delta.dy * scale;
      _txController.removeListener(_onTransformChanged);
      _txController.value = shifted;
      _txController.addListener(_onTransformChanged);
    }
    _lastWorldOrigin = resolved.worldOrigin;
    _cachedLayoutKey = key;
    _cachedLayout = resolved;
    return resolved;
  }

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
    } else if (mounted) {
      setState(() {});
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

  void _setInitialFit(ResolvedWorkbenchLayout layout) {
    if (_initialFitDone || _viewportSize.width <= 0) return;
    _initialFitDone = true;
    _lastWorldOrigin = layout.worldOrigin;
    final scale = (_viewportSize.width / 540.0).clamp(0.68, 0.90);
    // Focus comfortably on Rack A & Rack B rather than empty negative padding
    final tx = 4.0 + layout.worldOrigin.dx * scale;
    final ty = -8.0 + layout.worldOrigin.dy * scale;
    final m = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
    _txController.removeListener(_onTransformChanged);
    _txController.value = m;
    _txController.addListener(_onTransformChanged);
    _currentScale = scale;
  }

  void _fitToView(
    ResolvedWorkbenchLayout layout, {
    List<HardwareComponent>? focusFiltered,
  }) {
    double minX = double.infinity;
    double minY = double.infinity;
    double maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity;

    final targetRects = <Rect>[];
    if (focusFiltered != null &&
        focusFiltered.isNotEmpty &&
        !_filter.isEmpty) {
      for (final c in focusFiltered) {
        final r = layout.componentRects[c.id];
        if (r != null) targetRects.add(r);
      }
    } else {
      targetRects.addAll(layout.rackRects.values);
      targetRects.addAll(layout.projectRects.values);
      targetRects.addAll(layout.procurementStickies.map((s) => s.rect));
    }

    for (final r in targetRects) {
      final lr = layout.toLocalRect(r);
      minX = math.min(minX, lr.left);
      minY = math.min(minY, lr.top);
      maxX = math.max(maxX, lr.right);
      maxY = math.max(maxY, lr.bottom);
    }
    if (!minX.isFinite) {
      minX = 0;
      minY = 0;
      maxX = layout.worldSize.width;
      maxY = layout.worldSize.height;
    }

    const pad = 28.0;
    final contentW = (maxX - minX) + pad * 2;
    final contentH = (maxY - minY) + pad * 2;
    final usableH = math.max(200.0, _viewportSize.height - 96);
    final scale = math
        .min(_viewportSize.width / contentW, usableH / contentH)
        .clamp(0.32, 1.35);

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
    final nextScale = (curScale * factor).clamp(0.30, 2.2);
    final ratio = nextScale / curScale;
    if ((ratio - 1.0).abs() < 0.001) return;

    final focal = Offset(_viewportSize.width / 2, _viewportSize.height * 0.42);
    final tx = cur.storage[12];
    final ty = cur.storage[13];
    final localX = (focal.dx - tx) / curScale;
    final localY = (focal.dy - ty) / curScale;
    final newTx = focal.dx - localX * nextScale;
    final newTy = focal.dy - localY * nextScale;

    final target = Matrix4.identity()
      ..translateByDouble(newTx, newTy, 0, 1)
      ..scaleByDouble(nextScale, nextScale, 1, 1);
    _animateToMatrix(target);
  }

  void _panToWorldCenter(Offset worldCenter, {double? scale}) {
    final localCenter = worldCenter - _lastWorldOrigin;
    final targetScale =
        (scale ?? _txController.value.getMaxScaleOnAxis()).clamp(0.30, 2.2);
    final tx = _viewportSize.width / 2 - localCenter.dx * targetScale;
    final ty = (_viewportSize.height * 0.44) - localCenter.dy * targetScale;
    final m = Matrix4.identity()
      ..translateByDouble(tx, ty, 0, 1)
      ..scaleByDouble(targetScale, targetScale, 1, 1);
    _animateToMatrix(m);
  }

  Rect _viewportInWorld() {
    final m = _txController.value;
    final inv = Matrix4.tryInvert(m);
    if (inv == null) {
      return Rect.fromLTWH(
        _lastWorldOrigin.dx,
        _lastWorldOrigin.dy,
        _viewportSize.width,
        _viewportSize.height,
      );
    }
    final tl = MatrixUtils.transformPoint(inv, Offset.zero) + _lastWorldOrigin;
    final br = MatrixUtils.transformPoint(
          inv,
          Offset(_viewportSize.width, _viewportSize.height),
        ) +
        _lastWorldOrigin;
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

  void _openProjectProfile(String projectId) {
    if (!mounted) return;
    context.push('/project/$projectId');
  }

  Future<void> _openFilters(List<HardwareComponent> all) async {
    final rackIds = all.map((c) => c.effectiveRackId).toSet().toList()..sort();
    final tags = all
        .expand((c) => c.tags.map((t) => t.toLowerCase()))
        .toSet()
        .toList()
      ..sort();
    final next = await VaultFilterSheet.show(
      context,
      initial: _filter,
      availableRackIds: rackIds,
      availableTags: tags,
    );
    if (next != null && mounted) {
      setState(() => _filter = next);
    }
  }

  Future<void> _triggerAutoArrange(
    BuildContext context,
    WorkbenchProvider workbench,
    List<HardwareComponent> components,
    List<HardwareProject> projects,
  ) async {
    // Ensure no stale drag/animation locks block repeated Auto Arrange calls
    _animController.stop();
    _isDraggingNode = false;
    _frozenWorldOrigin = null;
    _rackDragDeltas.clear();
    _projDragDeltas.clear();
    _noteDragDeltas.clear();

    var resetPins = false;
    if (workbench.hasPinnedNodes) {
      final choice = await showDialog<String>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          title: const Text('Auto Arrange'),
          content: const Text(
            'You have manually pinned node positions on the workbench. Keep them where they are, or reset all positions?',
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, 'keep'),
              child: const Text('Keep Pinned'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, 'reset'),
              child: const Text('Reset All'),
            ),
          ],
        ),
      );
      if (choice == null || !mounted) return;
      resetPins = choice == 'reset';
    }

    final (arrangedRacks, arrangedProjects) = WorkbenchLayoutEngine.autoArrange(
      components: components,
      projects: projects,
      existingRacks: workbench.racks,
      existingProjects: workbench.projectNodes,
      resetPins: resetPins,
    );
    await workbench.applyAutoArrange(
      arrangedRacks,
      arrangedProjects,
      resetPins: resetPins,
    );
    if (!mounted) return;
    setState(() {
      _cachedLayoutKey = null;
      _cachedLayout = null;
    });
    if (context.mounted) {
      StudioFeedback.success(
        context,
        resetPins
            ? 'All racks and projects reset cleanly.'
            : 'Workbench auto-arranged cleanly.',
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final fresh = WorkbenchLayoutEngine.compute(
        components: components,
        projects: projects,
        preferredRacks: workbench.racks,
        preferredProjectNodes: workbench.projectNodes,
        userAnnotations: workbench.annotations,
        pendingOrders: const [],
      );
      _fitToView(fresh);
    });
  }

  void _showProjectActionsSheet(
    BuildContext context,
    HardwareProject p,
    bool isPinned,
  ) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: ObsidianColors.surfacePrimary,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
              children: [
                Text(
                  p.name,
                  style: ObsidianTypography.sans(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                _sheetAction(
                  icon: Icons.open_in_new_rounded,
                  label: 'Open Project Profile',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openProjectProfile(p.id);
                  },
                ),
                if (isPinned)
                  _sheetAction(
                    icon: Icons.push_pin_outlined,
                    label: 'Unpin (Auto Position)',
                    onTap: () async {
                      Navigator.pop(ctx);
                      await context
                          .read<WorkbenchProvider>()
                          .unpinProjectNode(p.id);
                    },
                  ),
                _sheetAction(
                  icon: Icons.hub_outlined,
                  label: 'Highlight Connections',
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() {
                      _selectedProjectId = p.id;
                      _selectedComponentId = null;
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

  void _showComponentActionsSheet(
    BuildContext context,
    HardwareComponent comp,
    Rect? compRect,
  ) {
    final procurement = context.read<ProcurementProvider>();
    final incoming = procurement.incomingQuantityForComponent(comp.id);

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
                            incoming > 0
                                ? '${comp.sku} · ${comp.availableQuantity}/${comp.totalQuantity} avail · $incoming incoming'
                                : '${comp.sku} · ${comp.availableQuantity}/${comp.totalQuantity} avail',
                            style: ObsidianTypography.mono(fontSize: 11),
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
                  icon: Icons.local_shipping_outlined,
                  label: 'Order More / Record Purchase',
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/orders/new?componentId=${comp.id}');
                  },
                ),
                _sheetAction(
                  icon: Icons.add_box_outlined,
                  label: 'Quick Restock (+5)',
                  onTap: () async {
                    Navigator.pop(ctx);
                    await context.read<InventoryProvider>().restockComponent(
                          comp.id,
                          5,
                          note: 'Quick restock from Vault',
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Restocked 5 units of ${comp.name}.'),
                        ),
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

  Widget _compactIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
    bool showDot = false,
    Color? activeColor,
  }) {
    final tint = activeColor ?? ObsidianColors.sage;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive
            ? tint.withValues(alpha: 0.16)
            : ObsidianColors.surfaceSecondary,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive
                    ? tint.withValues(alpha: 0.55)
                    : ObsidianColors.outline,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: isActive ? tint : ObsidianColors.textPrimary,
                ),
                if (showDot)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: ObsidianColors.coral,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: ObsidianColors.surfaceSecondary,
                          width: 1,
                        ),
                      ),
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
    final projectProvider = context.watch<ProjectProvider>();
    final settings = context.watch<SettingsProvider>();
    final workbench = context.watch<WorkbenchProvider>();
    final procurement = context.watch<ProcurementProvider>();

    final components = inventory.components;
    final projects = projectProvider.projects;
    final lowStockCount = inventory.lowStockComponents.length;
    final pendingOrdersCount = procurement.pendingOrdersCount;

    final filteredComponents = components
        .where((c) => _filter.matches(c, procurement))
        .toList();
    final filteredIds = filteredComponents.map((c) => c.id).toSet();
    final isFiltering = !_filter.isEmpty;

    // True Canvas Filtering & Show Projects toggle (never mutates persisted layout!)
    final visibleComponents = isFiltering ? filteredComponents : components;
    final visibleRackIds = visibleComponents.map((c) => c.effectiveRackId).toSet();
    final visibleRacks = isFiltering
        ? workbench.racks.where((r) => visibleRackIds.contains(r.rackId)).toList()
        : workbench.racks;
    final visibleProjects = !settings.showProjects
        ? const <HardwareProject>[]
        : (isFiltering
            ? projects
                .where((p) => p.allocations.any(
                      (a) => a.quantity > 0 && filteredIds.contains(a.componentId),
                    ))
                .toList()
            : projects);
    final visibleProjectIds = visibleProjects.map((p) => p.id).toSet();
    final visibleNotes = workbench.annotations.where((a) {
      if (a.attachedType == AnnotationAttachmentType.component &&
          a.attachedId != null) {
        return !isFiltering || filteredIds.contains(a.attachedId);
      }
      if (a.attachedType == AnnotationAttachmentType.project &&
          a.attachedId != null) {
        return settings.showProjects && visibleProjectIds.contains(a.attachedId);
      }
      if (a.attachedType == AnnotationAttachmentType.rack &&
          a.attachedId != null) {
        return !isFiltering || visibleRackIds.contains(a.attachedId);
      }
      return true;
    }).toList();
    final visibleOrders = isFiltering
        ? procurement.pendingOrders
            .where((o) => o.items.any(
                  (i) => i.componentId != null && filteredIds.contains(i.componentId),
                ))
            .toList()
        : procurement.pendingOrders;

    // Geometry-only memoized layout (live component/project objects resolved below!)
    final layout = _resolveLayout(
      components: visibleComponents,
      projects: visibleProjects,
      racks: visibleRacks,
      projNodes: workbench.projectNodes,
      notes: visibleNotes,
      pendingOrders: visibleOrders,
    );

    final compRects = layout.componentRects;
    final projectRects = layout.projectRects;
    final worldSize = layout.worldSize;

    // Honor pending focus requests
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

    final query = _searchController.text.trim().toLowerCase();
    final searchMatches = query.isEmpty
        ? const <HardwareComponent>[]
        : filteredComponents.where((c) {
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
            // Compact R03 Header (NO repeated EloRack | Obsidian Studio strip, NO subtitle)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ObsidianTokens.pagePaddingH,
                8,
                ObsidianTokens.pagePaddingH,
                6,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'Vault',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.sans(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: ObsidianColors.textPrimary,
                            letterSpacing: -0.9,
                            height: 1.05,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Orders button
                      Material(
                        color: pendingOrdersCount > 0
                            ? ObsidianColors.amberTint
                            : ObsidianColors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => context.push('/orders'),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: pendingOrdersCount > 0
                                    ? ObsidianColors.amber.withValues(alpha: 0.5)
                                    : ObsidianColors.outline,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_shipping_outlined,
                                  size: 15.5,
                                  color: pendingOrdersCount > 0
                                      ? ObsidianColors.amber
                                      : ObsidianColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  pendingOrdersCount > 0
                                      ? '$pendingOrdersCount'
                                      : 'Orders',
                                  style: ObsidianTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: pendingOrdersCount > 0
                                        ? ObsidianColors.amber
                                        : ObsidianColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _compactIconBtn(
                        icon: Icons.notifications_none_rounded,
                        tooltip: 'Low stock alerts',
                        showDot: lowStockCount > 0 && settings.lowStockAlerts,
                        onTap: () => LowStockSheet.show(context),
                      ),
                      const SizedBox(width: 6),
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
                          onNewRack: () => RackManagementSheet.show(context),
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
                  const SizedBox(height: 6),

                  // Compact live metrics strip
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
                          borderRadius: BorderRadius.circular(6),
                          child: _summaryMetric(
                            icon: Icons.warning_amber_rounded,
                            iconColor: lowStockCount > 0
                                ? ObsidianColors.amber
                                : ObsidianColors.sage,
                            value: '$lowStockCount',
                            label: 'low',
                            valueColor: lowStockCount > 0
                                ? ObsidianColors.textPrimary
                                : ObsidianColors.sage,
                          ),
                        ),
                        if (procurement.totalIncomingUnits > 0) ...[
                          _summaryPipe(),
                          InkWell(
                            onTap: () => context.push('/orders'),
                            borderRadius: BorderRadius.circular(6),
                            child: _summaryMetric(
                              icon: Icons.schedule_rounded,
                              iconColor: ObsidianColors.stickyYellow,
                              value: '${procurement.totalIncomingUnits}',
                              label: 'incoming',
                              valueColor: ObsidianColors.stickyYellow,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Compact R03.5 Search + Filter + Minimap + Inventory List row
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 40,
                          child: TextField(
                            controller: _searchController,
                            focusNode: _searchFocusNode,
                            onChanged: (_) => setState(() {}),
                            style: ObsidianTypography.sans(
                              fontSize: 13.5,
                              color: ObsidianColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 0,
                              ),
                              hintText: 'Search components...',
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 18,
                                color: ObsidianColors.textMuted,
                              ),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_searchController.text.isNotEmpty)
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {});
                                      },
                                    ),
                                  IconButton(
                                    tooltip: 'Filter components',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 34,
                                      minHeight: 34,
                                    ),
                                    onPressed: () => _openFilters(components),
                                    icon: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Icon(
                                          Icons.filter_list_rounded,
                                          size: 19,
                                          color: _filter.activeCount > 0
                                              ? ObsidianColors.sage
                                              : ObsidianColors.textSecondary,
                                        ),
                                        if (_filter.activeCount > 0)
                                          Positioned(
                                            right: -5,
                                            top: -4,
                                            child: Container(
                                              padding: const EdgeInsets.all(2.5),
                                              decoration: const BoxDecoration(
                                                color: ObsidianColors.sage,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Text(
                                                '${_filter.activeCount}',
                                                style: ObsidianTypography.mono(
                                                  fontSize: 8,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      ObsidianColors.textInverse,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _compactIconBtn(
                        icon: settings.showMinimap
                            ? Icons.map_rounded
                            : Icons.map_outlined,
                        tooltip: settings.showMinimap
                            ? 'Hide minimap'
                            : 'Show minimap',
                        isActive: settings.showMinimap,
                        onTap: () =>
                            settings.setShowMinimap(!settings.showMinimap),
                      ),
                      const SizedBox(width: 6),
                      _compactIconBtn(
                        icon: Icons.format_list_bulleted_rounded,
                        tooltip: 'Open Inventory List',
                        onTap: () => context.push('/vault/inventory'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Interactive spatial canvas viewport
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  _viewportSize =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  if (!_initialFitDone && constraints.maxWidth > 0) {
                    _setInitialFit(layout);
                  }

                  return Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      // Subtle fixed dot grid backdrop
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: DotGridPainter(
                              spacing: ObsidianTokens.dotGridSpacing *
                                  _currentScale.clamp(0.65, 1.35),
                              offset: Offset(
                                _txController.value.storage[12] %
                                    ObsidianTokens.dotGridSpacing,
                                _txController.value.storage[13] %
                                    ObsidianTokens.dotGridSpacing,
                              ),
                              color:
                                  ObsidianColors.dotGrid.withValues(alpha: 0.34),
                            ),
                          ),
                        ),
                      ),

                      InteractiveViewer(
                        transformationController: _txController,
                        constrained: false,
                        boundaryMargin: const EdgeInsets.all(420),
                        minScale: 0.30,
                        maxScale: 2.2,
                        panEnabled: !_isArrangeMode && !_isDraggingNode,
                        scaleEnabled: !_isDraggingNode,
                        child: SizedBox(
                          width: worldSize.width,
                          height: worldSize.height,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Layer 0: Background tap-to-deselect
                              Positioned.fill(
                                child: GestureDetector(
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
                                ),
                              ),

                              // Layer 1: Subtle world-space maker doodles
                              Positioned(
                                left: 292 - layout.worldOrigin.dx,
                                top: 18 - layout.worldOrigin.dy,
                                child: const SmilingChipDoodle(
                                  size: 58,
                                  rotation: 0.25,
                                ),
                              ),
                              Positioned(
                                left: 16 - layout.worldOrigin.dx,
                                top: worldSize.height - 160,
                                child: const CoffeeRingMark(
                                  size: 86,
                                  opacity: 0.45,
                                ),
                              ),
                              Positioned(
                                left: 112 - layout.worldOrigin.dx,
                                top: worldSize.height - 122,
                                child: const MakerEasterEggText(
                                  text: '0 magic smoke ♡',
                                  rotation: -0.06,
                                  fontSize: 20,
                                ),
                              ),

                              // Layer 2: Racks resolving LIVE HardwareComponent objects from InventoryProvider
                              for (final rack in layout.racks)
                                Builder(builder: (_) {
                                  final liveMembers = (layout
                                              .componentIdsByRack[rack.rackId] ??
                                          const <String>[])
                                      .map(inventory.getComponentById)
                                      .whereType<HardwareComponent>()
                                      .toList();
                                  final localPos =
                                      layout.toLocalOffset(rack.position);
                                  final regionWidget = VaultRackRegion(
                                    rack: rack,
                                    components: liveMembers,
                                    lod: _lod,
                                    isArrangeMode: _isArrangeMode,
                                    highlightedComponentId:
                                        _highlightedComponentId,
                                    selectedComponentId: _selectedComponentId,
                                    onComponentTap: (c) =>
                                        context.push('/component/${c.id}'),
                                    onComponentLongPress: (c) =>
                                        _showComponentActionsSheet(
                                      context,
                                      c,
                                      compRects[c.id],
                                    ),
                                  );
                                  return Positioned(
                                    key: ValueKey('vault-rack-${rack.rackId}'),
                                    left: localPos.dx,
                                    top: localPos.dy,
                                    child: _isArrangeMode
                                        ? GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onPanStart: (_) {
                                              _animController.stop();
                                              setState(() {
                                                _isDraggingNode = true;
                                                _frozenWorldOrigin =
                                                    layout.worldOrigin;
                                              });
                                            },
                                            onPanUpdate: (d) {
                                              final prev =
                                                  _rackDragDeltas[rack.rackId] ??
                                                      Offset.zero;
                                              setState(() {
                                                _rackDragDeltas[rack.rackId] =
                                                    prev + d.delta;
                                              });
                                            },
                                            onPanCancel: () {
                                              setState(() {
                                                _rackDragDeltas
                                                    .remove(rack.rackId);
                                                _isDraggingNode = false;
                                                _frozenWorldOrigin = null;
                                              });
                                            },
                                            onPanEnd: (_) {
                                              final delta = _rackDragDeltas
                                                  .remove(rack.rackId);
                                              _isDraggingNode = false;
                                              _frozenWorldOrigin = null;
                                              if (delta != null) {
                                                // Commit synchronously in-memory BEFORE releasing
                                                // build so zero intermediate snap frame occurs!
                                                workbench.moveRack(
                                                  rack.rackId,
                                                  rack.x,
                                                  rack.y,
                                                );
                                              }
                                              setState(() {});
                                            },
                                            child: regionWidget,
                                          )
                                        : regionWidget,
                                  );
                                }),

                              // Layer 3: Obstacle-aware Bézier splines
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: RepaintBoundary(
                                    child: CustomPaint(
                                      painter: WorkbenchConnectionPainter(
                                        edges: layout.edges,
                                        annotations: layout.annotations,
                                        procurementStickies:
                                            layout.procurementStickies,
                                        componentRects: compRects,
                                        rackRects: layout.rackRects,
                                        projectRects: projectRects,
                                        showProjectConnections:
                                            settings.showConnections,
                                        selectedComponentId:
                                            _selectedComponentId,
                                        selectedProjectId: _selectedProjectId,
                                        zoomScale: _currentScale,
                                        worldOrigin: layout.worldOrigin,
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Layer 4: Live Project nodes (hidden cleanly when Show Projects is off)
                              if (settings.showProjects)
                                for (final p in visibleProjects)
                                  if (projectRects.containsKey(p.id))
                                  Builder(builder: (_) {
                                    final localRect =
                                        layout.toLocalRect(projectRects[p.id]!);
                                    final isPinned =
                                        layout.pinnedProjectIds.contains(p.id);
                                    final nodeWidget = VaultProjectNode(
                                      project: p,
                                      isSelected: p.id == _selectedProjectId,
                                      isArrangeMode: _isArrangeMode,
                                      isPinned: isPinned,
                                      onTap: () => _openProjectProfile(p.id),
                                      onLongPress: () =>
                                          _showProjectActionsSheet(
                                        context,
                                        p,
                                        isPinned,
                                      ),
                                    );
                                    return Positioned(
                                      key: ValueKey('vault-project-${p.id}'),
                                      left: localRect.left,
                                      top: localRect.top,
                                      child: _isArrangeMode
                                          ? GestureDetector(
                                              behavior: HitTestBehavior.opaque,
                                              onTap: () =>
                                                  _openProjectProfile(p.id),
                                              onPanStart: (_) {
                                                _animController.stop();
                                                setState(() {
                                                  _isDraggingNode = true;
                                                  _frozenWorldOrigin =
                                                      layout.worldOrigin;
                                                });
                                              },
                                              onPanUpdate: (d) {
                                                final prev =
                                                    _projDragDeltas[p.id] ??
                                                        Offset.zero;
                                                setState(() {
                                                  _projDragDeltas[p.id] =
                                                      prev + d.delta;
                                                });
                                              },
                                              onPanCancel: () {
                                                setState(() {
                                                  _projDragDeltas.remove(p.id);
                                                  _isDraggingNode = false;
                                                  _frozenWorldOrigin = null;
                                                });
                                              },
                                              onPanEnd: (_) {
                                                final delta = _projDragDeltas
                                                    .remove(p.id);
                                                final r = projectRects[p.id]!;
                                                _isDraggingNode = false;
                                                _frozenWorldOrigin = null;
                                                if (delta != null) {
                                                  // Commit synchronously in-memory BEFORE releasing
                                                  // build so zero intermediate snap frame occurs!
                                                  workbench.moveProjectNode(
                                                    p.id,
                                                    r.left,
                                                    r.top,
                                                    pin: true,
                                                  );
                                                }
                                                setState(() {});
                                              },
                                              child: nodeWidget,
                                            )
                                          : nodeWidget,
                                    );
                                  }),

                              // Layer 5: Auto-generated Procurement Sticky Notes
                              for (final sticky in layout.procurementStickies)
                                Positioned(
                                  key: ValueKey(
                                      'procurement-sticky-${sticky.componentId}'),
                                  left: layout.toLocalOffset(sticky.rect.topLeft).dx,
                                  top: layout.toLocalOffset(sticky.rect.topLeft).dy,
                                  child: _ProcurementStickyNote(
                                    spec: sticky,
                                    onTap: () {
                                      if (sticky.orderIds.length == 1) {
                                        context.push(
                                            '/orders/${sticky.orderIds.first}');
                                      } else {
                                        context.push(
                                            '/orders?componentId=${sticky.componentId}');
                                      }
                                    },
                                  ),
                                ),

                              // Layer 6: Persistent user annotations
                              for (final note in layout.annotations)
                                Builder(builder: (_) {
                                  final localPos =
                                      layout.toLocalOffset(note.position);
                                  return Positioned(
                                    key: ValueKey('vault-note-${note.id}'),
                                    left: localPos.dx,
                                    top: localPos.dy,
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
                                  );
                                }),
                            ],
                          ),
                        ),
                      ),

                      // Arrange Mode pill bar
                      if (_isArrangeMode)
                        Positioned(
                          top: 10,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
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
                                  'Arrange',
                                  style: ObsidianTypography.sans(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.sand,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () => _triggerAutoArrange(
                                    context,
                                    workbench,
                                    components,
                                    projects,
                                  ),
                                  child: Text(
                                    'Auto',
                                    style: ObsidianTypography.sans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: ObsidianColors.sage,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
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
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () =>
                                      RackManagementSheet.show(context),
                                  child: Text(
                                    'Racks',
                                    style: ObsidianTypography.sans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: ObsidianColors.sand,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Toggleable Minimap overlay (removed completely when hidden!)
                      if (settings.showMinimap)
                        Positioned(
                          key: const ValueKey('vault-minimap'),
                          top: 8,
                          right: 16,
                          child: WorkbenchMinimap(
                            worldOrigin: layout.worldOrigin,
                            worldSize: worldSize,
                            viewportInWorld: _viewportInWorld(),
                            rackRects: layout.rackRects,
                            projectRects: projectRects,
                            onPanToWorldCenter: (pt) => _panToWorldCenter(pt),
                            onFitToView: () => _fitToView(
                              layout,
                              focusFiltered: filteredComponents,
                            ),
                          ),
                        ),

                      // Collapsible Canvas Toolbar + Independent Focus Button
                      Positioned(
                        right: 14,
                        bottom: ObsidianTokens.dockClearance,
                        child: CanvasToolbar(
                          isExpanded: _isToolbarExpanded,
                          isArrangeMode: _isArrangeMode,
                          showConnections: settings.showConnections,
                          showProjects: settings.showProjects,
                          onToggleExpanded: () => setState(
                            () => _isToolbarExpanded = !_isToolbarExpanded,
                          ),
                          onToggleArrangeMode: () => setState(
                            () => _isArrangeMode = !_isArrangeMode,
                          ),
                          onZoomIn: () => _zoomBy(1.22),
                          onZoomOut: () => _zoomBy(1 / 1.22),
                          onFitToView: () => _fitToView(
                            layout,
                            focusFiltered: filteredComponents,
                          ),
                          onToggleConnections: () => settings
                              .setShowConnections(!settings.showConnections),
                          onToggleProjects: () =>
                              settings.setShowProjects(!settings.showProjects),
                          onManageRacks: () =>
                              RackManagementSheet.show(context),
                        ),
                      ),

                      if (components.isNotEmpty && isFiltering && filteredComponents.isEmpty)
                        Center(
                          child: Container(
                            margin: const EdgeInsets.all(32),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: ObsidianColors.surfacePrimary.withValues(alpha: 0.96),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: ObsidianColors.outline),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.filter_alt_off_rounded,
                                  size: 40,
                                  color: ObsidianColors.sand,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No matching components',
                                  style: ObsidianTypography.sans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Clear or relax your active filters to restore the full workbench.',
                                  textAlign: TextAlign.center,
                                  style: ObsidianTypography.sans(
                                    fontSize: 12.5,
                                    color: ObsidianColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  onPressed: () => setState(
                                    () => _filter = VaultFilterState.empty,
                                  ),
                                  icon: const Icon(Icons.close_rounded, size: 17),
                                  label: const Text('Clear Filters'),
                                ),
                              ],
                            ),
                          ),
                        ),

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
                                  color: Colors.black.withValues(alpha: 0.45),
                                  blurRadius: 16,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: searchMatches.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      'No matching components found.',
                                      style: ObsidianTypography.sans(
                                        fontSize: 13,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    itemCount: searchMatches.length,
                                    separatorBuilder: (_, _) => const Divider(
                                      height: 1,
                                      color: ObsidianColors.outlineSubtle,
                                    ),
                                    itemBuilder: (_, idx) {
                                      final comp = searchMatches[idx];
                                      return ListTile(
                                        dense: true,
                                        leading: HardwareIllustration(
                                          component: comp,
                                          size: 38,
                                        ),
                                        title: Text(
                                          comp.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: ObsidianTypography.sans(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          '${comp.sku} · ${comp.availableQuantity}/${comp.totalQuantity} avail',
                                          style: ObsidianTypography.mono(
                                            fontSize: 10.5,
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
        Icon(icon, size: 14, color: iconColor),
        const SizedBox(width: 4),
        Text(
          value,
          style: ObsidianTypography.sans(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ).copyWith(fontFeatures: ObsidianTypography.tabularFeatures),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: ObsidianTypography.sans(
            fontSize: 11.5,
            color: ObsidianColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _summaryPipe() => Container(
        width: 1,
        height: 11,
        margin: const EdgeInsets.symmetric(horizontal: 7),
        color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
      );
}

/// Auto-derived, read-only sticky note linked directly to pending [PurchaseOrder]s.
class _ProcurementStickyNote extends StatelessWidget {
  final ProcurementStickySpec spec;
  final VoidCallback onTap;

  const _ProcurementStickyNote({
    required this.spec,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final eta = spec.earliestEta != null
        ? 'ETA: ${DateFormat('MMM d').format(spec.earliestEta!)}'
        : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.rotate(
            angle: -0.055,
            child: Container(
              width: WorkbenchLayoutEngine.stickyWidth,
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
              decoration: BoxDecoration(
                color: ObsidianColors.stickyYellow,
                borderRadius: BorderRadius.circular(5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.36),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    spec.displayText,
                    textAlign: TextAlign.center,
                    style: ObsidianTypography.hand(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.stickyInk,
                      height: 0.96,
                    ),
                  ),
                  if (eta != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      eta,
                      style: ObsidianTypography.mono(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.stickyInk.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            top: -6,
            left: 38,
            child: IgnorePointer(
              child: Transform.rotate(
                angle: -0.05,
                child: Container(
                  width: 34,
                  height: 13,
                  decoration: BoxDecoration(
                    color: ObsidianColors.tape.withValues(alpha: 0.76),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            right: -18,
            top: -6,
            child: SparkStrokes(size: 16),
          ),
        ],
      ),
    );
  }
}
