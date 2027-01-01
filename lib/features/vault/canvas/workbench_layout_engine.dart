import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../models/hardware_component.dart';
import '../../../models/hardware_project.dart';
import '../../../models/purchase_order.dart';
import '../../../models/workbench_layout.dart';
import 'workbench_geometry.dart';

/// Pure geometry-and-ID layout snapshot for the infinite Vault canvas.
///
/// IMPORTANT (R03 §2.2): This cache intentionally holds NO `HardwareComponent`
/// or `HardwareProject` model instances — only IDs, world rectangles, edges,
/// and origin/size metrics. Live quantities, names, SKUs, statuses, and stock
/// indicators are always read directly from authoritative providers at build
/// time so edits propagate immediately without stale snapshots.
class ResolvedWorkbenchLayout {
  final List<RackLayout> racks;
  final Map<String, List<String>> componentIdsByRack;
  final Map<String, Rect> rackRects;
  final Map<String, Rect> componentRects;
  final Map<String, Rect> projectRects;
  final Set<String> pinnedProjectIds;
  final Set<String> pinnedRackIds;
  final List<WorkbenchAnnotation> annotations;
  final List<ProcurementStickySpec> procurementStickies;
  final List<AllocationEdge> edges;

  /// Top-left world coordinate mapped to `(0, 0)` inside the canvas Stack.
  /// Allows arbitrary negative world coordinates (e.g. dragging a project left
  /// of Rack A or above existing racks) without clipping hit tests.
  final Offset worldOrigin;
  final Size worldSize;

  const ResolvedWorkbenchLayout({
    required this.racks,
    required this.componentIdsByRack,
    required this.rackRects,
    required this.componentRects,
    required this.projectRects,
    this.pinnedProjectIds = const {},
    this.pinnedRackIds = const {},
    required this.annotations,
    required this.procurementStickies,
    required this.edges,
    this.worldOrigin = Offset.zero,
    required this.worldSize,
  });

  /// Converts a world rectangle into non-negative local canvas Stack coords.
  Rect toLocalRect(Rect worldRect) => worldRect.shift(-worldOrigin);

  /// Converts a world point into non-negative local canvas Stack coords.
  Offset toLocalOffset(Offset worldOffset) => worldOffset - worldOrigin;
}

/// Automatically derived procurement sticky note descriptor sourced strictly
/// from active pending [PurchaseOrder] records.
class ProcurementStickySpec {
  final String componentId;
  final int incomingQty;
  final int orderCount;
  final DateTime? earliestEta;
  final List<String> orderIds;
  final Rect rect;

  const ProcurementStickySpec({
    required this.componentId,
    required this.incomingQty,
    required this.orderCount,
    required this.earliestEta,
    required this.orderIds,
    required this.rect,
  });

  String get displayText {
    if (orderCount > 1) {
      return '$incomingQty incoming\n$orderCount orders';
    }
    return 'Ordered\n$incomingQty more!';
  }
}

/// Deterministic, relationship-aware, collision-free spatial layout engine.
///
/// Placement weights (tuned visually on Obsidian Studio Vault):
/// - `wDistance = 1.0`: total distance to allocated component anchors.
/// - `wUnrelatedRackCross = 4200.0`: penalty for a direct spline passing
///   through an unrelated rack region.
/// - `wEdgeCross = 680.0`: penalty per edge crossing with already-placed edges.
/// - `wDisplacement = 0.55`: keeps unpinned projects stable near prior spots.
/// - `wWorkspaceExpansion = 0.14`: gently discourages scattering far outward.
/// - `wCongestion = 260.0`: slight penalty for crowding near another project.
///
/// Hard constraint: zero overlap between racks, project nodes, and non-warning
/// annotations. Supports negative world coordinates via `worldOrigin` rebasing so
/// users can place nodes to the left of or above Rack A freely.
class WorkbenchLayoutEngine {
  WorkbenchLayoutEngine._();

  static const double rackGapX = 28.0;
  static const double rackGapY = 30.0;
  static const double nodeMargin = 16.0;
  static const double stickyWidth = 114.0;
  static const double stickyHeight = 76.0;

  static const double wDistance = 1.0;
  static const double wUnrelatedRackCross = 4200.0;
  static const double wEdgeCross = 680.0;
  static const double wDisplacement = 0.55;
  static const double wWorkspaceExpansion = 0.14;
  static const double wCongestion = 260.0;

  static ResolvedWorkbenchLayout compute({
    required List<HardwareComponent> components,
    required List<HardwareProject> projects,
    required List<RackLayout> preferredRacks,
    required List<ProjectNodeLayout> preferredProjectNodes,
    required List<WorkbenchAnnotation> userAnnotations,
    required List<PurchaseOrder> pendingOrders,
    Map<String, Offset> rackDragDeltas = const {},
    Map<String, Offset> projectDragDeltas = const {},
    Map<String, Offset> noteDragDeltas = const {},
  }) {
    final byRack = WorkbenchGeometry.groupByRack(components);
    final componentIdsByRack = <String, List<String>>{
      for (final e in byRack.entries) e.key: e.value.map((c) => c.id).toList(),
    };
    final compRackById = <String, String>{
      for (final c in components) c.id: c.effectiveRackId,
    };

    // 1. Build rack list covering every real physical rack in inventory
    final rackMap = <String, RackLayout>{
      for (final r in preferredRacks) r.rackId: r,
    };
    var autoRackIdx = 0;
    for (final rid in byRack.keys) {
      if (!rackMap.containsKey(rid)) {
        final letter = rid.replaceFirst('rack-', '').toUpperCase();
        final code = letter.length == 1
            ? 'Rack $letter'
            : 'Rack ${letter.isEmpty ? 'G' : letter}';
        final col = autoRackIdx % 2;
        final row = 2 + (autoRackIdx ~/ 2);
        rackMap[rid] = RackLayout(
          rackId: rid,
          code: code,
          name: byRack[rid]!.first.category.label,
          x: col == 0 ? 20 : 20 + WorkbenchGeometry.rackWidth + rackGapX,
          y: 44 + row * 380.0,
          variant: (autoRackIdx + 3) % 7,
        );
        autoRackIdx++;
      }
    }

    final pinnedRackIds = <String>{
      for (final r in rackMap.values)
        if (r.isPinned) r.rackId,
    };

    // Sort racks stably (pinned first or top-to-bottom so expanded upper racks push lower racks)
    final sortedRackIds = rackMap.keys.toList()..sort();
    final positionedRacks = sortedRackIds.map((rid) {
      final base = rackMap[rid]!;
      final delta = rackDragDeltas[rid] ?? Offset.zero;
      return base.copyWith(x: base.x + delta.dx, y: base.y + delta.dy);
    }).toList()
      ..sort((a, b) => a.y.compareTo(b.y));

    final racks = <RackLayout>[];
    final rackRects = <String, Rect>{};
    final occupiedRacks = <Rect>[];

    for (final r in positionedRacks) {
      final count = componentIdsByRack[r.rackId]?.length ?? 0;
      var rect = WorkbenchGeometry.computeRackRect(r, count);
      final isDragging = (rackDragDeltas[r.rackId] ?? Offset.zero) != Offset.zero;

      if (!isDragging) {
        for (var pass = 0; pass < 14; pass++) {
          Rect? hit;
          for (final other in occupiedRacks) {
            if (rect
                .inflate(rackGapY * 0.45)
                .overlaps(other.inflate(rackGapX * 0.35))) {
              hit = other;
              break;
            }
          }
          if (hit == null) break;
          rect = Rect.fromLTWH(
            rect.left,
            hit.bottom + rackGapY,
            rect.width,
            rect.height,
          );
        }
      }

      final resolvedRack = r.copyWith(x: rect.left, y: rect.top);
      racks.add(resolvedRack);
      rackRects[r.rackId] = rect;
      occupiedRacks.add(rect);
    }

    // 2. Compute authoritative world-space rects for every component ID inside its rack
    final compRects = <String, Rect>{};
    for (final r in racks) {
      final memberIds = componentIdsByRack[r.rackId] ?? const [];
      for (var i = 0; i < memberIds.length; i++) {
        compRects[memberIds[i]] = WorkbenchGeometry.computeComponentRect(r, i);
      }
    }

    // Core rack envelope for gentle workspace-expansion scoring
    Rect? coreEnvelope;
    for (final rr in rackRects.values) {
      coreEnvelope = coreEnvelope == null ? rr : coreEnvelope.expandToInclude(rr);
    }
    coreEnvelope ??= const Rect.fromLTWH(0, 0, 620, 680);

    // 3. Place project nodes using relationship-aware scoring + respect pinned nodes
    final visibleProjects = projects
        .where((p) => p.allocations.any((a) => a.quantity > 0))
        .toList();
    final projMap = <String, ProjectNodeLayout>{
      for (final n in preferredProjectNodes) n.projectId: n,
    };
    final pinnedProjectIds = <String>{
      for (final n in preferredProjectNodes)
        if (n.isPinned) n.projectId,
    };

    // Sort projects so single-rack pinned/tightly coupled projects claim clean slots first
    final orderedProjects = List<HardwareProject>.from(visibleProjects)
      ..sort((a, b) {
        final aPin = projMap[a.id]?.isPinned == true ? 0 : 1;
        final bPin = projMap[b.id]?.isPinned == true ? 0 : 1;
        if (aPin != bPin) return aPin.compareTo(bPin);
        final aRacks = a.allocations
            .where((al) => al.quantity > 0)
            .map((al) => compRackById[al.componentId])
            .whereType<String>()
            .toSet()
            .length;
        final bRacks = b.allocations
            .where((al) => al.quantity > 0)
            .map((al) => compRackById[al.componentId])
            .whereType<String>()
            .toSet()
            .length;
        if (aRacks != bRacks) return aRacks.compareTo(bRacks);
        return a.id.compareTo(b.id);
      });

    final occupiedForNodes = <Rect>[...rackRects.values];
    final placedEdges = <(Offset, Offset)>[];
    final projectRects = <String, Rect>{};

    for (final p in orderedProjects) {
      final pref = projMap[p.id];
      final drag = projectDragDeltas[p.id] ?? Offset.zero;
      final isPinned = pref?.isPinned == true;

      // Active connected component rects & associated rack IDs
      final connectedCompRects = <Rect>[];
      final associatedRackIds = <String>{};
      for (final a in p.allocations) {
        if (a.quantity <= 0) continue;
        final cr = compRects[a.componentId];
        if (cr != null) {
          connectedCompRects.add(cr);
          final rid = compRackById[a.componentId];
          if (rid != null) associatedRackIds.add(rid);
        }
      }

      Rect resolved;
      if (drag != Offset.zero && pref != null) {
        // Active dragging: follow pointer freely in EVERY direction (including negative X/Y)
        resolved = Rect.fromLTWH(
          pref.x + drag.dx,
          pref.y + drag.dy,
          WorkbenchGeometry.projectNodeWidth,
          WorkbenchGeometry.projectNodeHeight,
        );
      } else if (isPinned && pref != null) {
        // Pinned manual position: preserve exactly unless overlapping a rack or other node
        final candidate = WorkbenchGeometry.computeProjectRect(pref);
        resolved = _resolveNearestFreeRect(
          candidate,
          occupiedForNodes,
          margin: nodeMargin,
          allowNegative: true,
        );
      } else {
        // Relationship-aware candidate placement scoring across all 4 sides
        resolved = _scoreBestProjectPlacement(
          preferred: pref != null ? WorkbenchGeometry.computeProjectRect(pref) : null,
          connectedCompRects: connectedCompRects,
          associatedRackIds: associatedRackIds,
          rackRects: rackRects,
          obstacles: occupiedForNodes,
          placedProjectRects: projectRects.values.toList(),
          placedEdges: placedEdges,
          coreEnvelope: coreEnvelope,
        );
      }

      projectRects[p.id] = resolved;
      occupiedForNodes.add(resolved);
      for (final cr in connectedCompRects) {
        placedEdges.add((cr.center, resolved.center));
      }
    }

    // 4. User annotations (warning stickers intentionally sit on top-right of their component)
    final resolvedNotes = <WorkbenchAnnotation>[];
    for (final note in userAnnotations) {
      final drag = noteDragDeltas[note.id] ?? Offset.zero;
      var nx = note.x + drag.dx;
      var ny = note.y + drag.dy;

      if (drag == Offset.zero &&
          note.type != AnnotationType.warningSticker &&
          note.attachedType == AnnotationAttachmentType.component &&
          note.attachedId != null &&
          compRects.containsKey(note.attachedId!)) {
        final target = compRects[note.attachedId!]!;
        var rect = Rect.fromLTWH(
          nx,
          ny,
          note.type == AnnotationType.testedBadge ? 118 : stickyWidth,
          note.type == AnnotationType.testedBadge ? 30 : stickyHeight,
        );
        if (rect.overlaps(target.inflate(6))) {
          rect = Rect.fromLTWH(
            target.left + 8,
            target.bottom + 8,
            rect.width,
            rect.height,
          );
          final free = _resolveNearestFreeRect(
            rect,
            [...projectRects.values],
            margin: 10,
            allowNegative: true,
          );
          nx = free.left;
          ny = free.top;
        }
      } else if (drag == Offset.zero &&
          note.type == AnnotationType.warningSticker &&
          note.attachedType == AnnotationAttachmentType.component &&
          note.attachedId != null &&
          compRects.containsKey(note.attachedId!)) {
        final target = compRects[note.attachedId!]!;
        nx = target.right - 92;
        ny = target.top - 14;
      } else if (drag == Offset.zero &&
          note.type == AnnotationType.stickyNote &&
          note.attachedId == null) {
        final rect = _resolveNearestFreeRect(
          Rect.fromLTWH(nx, ny, stickyWidth, stickyHeight),
          occupiedForNodes,
          margin: 12,
          allowNegative: true,
        );
        nx = rect.left;
        ny = rect.top;
      }

      resolvedNotes.add(note.copyWith(x: nx, y: ny));
      if (note.type != AnnotationType.warningSticker) {
        occupiedForNodes.add(Rect.fromLTWH(
          nx,
          ny,
          stickyWidth,
          note.type == AnnotationType.testedBadge ? 30 : stickyHeight,
        ));
      }
    }

    // 5. Auto-derive procurement sticky notes strictly from active pending PurchaseOrders
    final incomingByComp = <String, _IncomingAgg>{};
    for (final order in pendingOrders) {
      if (!order.isPending) continue;
      for (final item in order.items) {
        final outstanding = item.outstandingQuantity;
        final cid = item.componentId;
        if (outstanding <= 0 || cid == null || !compRects.containsKey(cid)) {
          continue;
        }
        final agg = incomingByComp.putIfAbsent(cid, () => _IncomingAgg());
        agg.qty += outstanding;
        agg.orderIds.add(order.id);
        if (order.expectedDeliveryDate != null) {
          if (agg.earliestEta == null ||
              order.expectedDeliveryDate!.isBefore(agg.earliestEta!)) {
            agg.earliestEta = order.expectedDeliveryDate;
          }
        }
      }
    }

    final procurementStickies = <ProcurementStickySpec>[];
    for (final entry in incomingByComp.entries) {
      final compRect = compRects[entry.key]!;
      final preferred = Rect.fromLTWH(
        compRect.right + 28,
        compRect.center.dy - stickyHeight / 2,
        stickyWidth,
        stickyHeight,
      );
      final placed = _resolveNearestFreeRect(
        preferred,
        occupiedForNodes,
        margin: 14,
        allowNegative: true,
      );
      occupiedForNodes.add(placed);
      procurementStickies.add(ProcurementStickySpec(
        componentId: entry.key,
        incomingQty: entry.value.qty,
        orderCount: entry.value.orderIds.toSet().length,
        earliestEta: entry.value.earliestEta,
        orderIds: entry.value.orderIds.toSet().toList(),
        rect: placed,
      ));
    }

    // 6. Compute live allocation edges from resolved world rects
    final edges = WorkbenchGeometry.buildAllocationEdges(
      projects: visibleProjects,
      componentRects: compRects,
      projectRects: projectRects,
    );

    // 7. Stable generous canvas origin & bounds so dragging nodes freely into
    // negative X/Y NEVER shifts worldOrigin or jumps the viewport on release!
    // Only expands if a node actually leaves the [-1600, 3200] envelope.
    var minX = -1600.0;
    var minY = -1600.0;
    var maxX = 3200.0;
    var maxY = 3200.0;

    for (final r in [
      ...rackRects.values,
      ...projectRects.values,
      ...procurementStickies.map((s) => s.rect),
    ]) {
      minX = math.min(minX, r.left - WorkbenchGeometry.canvasMargin);
      minY = math.min(minY, r.top - WorkbenchGeometry.canvasMargin);
      maxX = math.max(maxX, r.right + WorkbenchGeometry.canvasMargin);
      maxY = math.max(maxY, r.bottom + WorkbenchGeometry.canvasMargin + 40);
    }
    for (final a in resolvedNotes) {
      minX = math.min(minX, a.x - WorkbenchGeometry.canvasMargin * 0.5);
      minY = math.min(minY, a.y - WorkbenchGeometry.canvasMargin * 0.5);
      maxX = math.max(maxX, a.x + 160 + WorkbenchGeometry.canvasMargin);
      maxY = math.max(maxY, a.y + 120 + WorkbenchGeometry.canvasMargin);
    }

    final origin = Offset(minX, minY);
    final worldSize = Size(maxX - minX, maxY - minY);

    return ResolvedWorkbenchLayout(
      racks: racks,
      componentIdsByRack: componentIdsByRack,
      rackRects: rackRects,
      componentRects: compRects,
      projectRects: projectRects,
      pinnedProjectIds: pinnedProjectIds,
      pinnedRackIds: pinnedRackIds,
      annotations: resolvedNotes,
      procurementStickies: procurementStickies,
      edges: edges,
      worldOrigin: origin,
      worldSize: worldSize,
    );
  }

  static Rect _scoreBestProjectPlacement({
    required Rect? preferred,
    required List<Rect> connectedCompRects,
    required Set<String> associatedRackIds,
    required Map<String, Rect> rackRects,
    required List<Rect> obstacles,
    required List<Rect> placedProjectRects,
    required List<(Offset, Offset)> placedEdges,
    required Rect coreEnvelope,
  }) {
    const w = WorkbenchGeometry.projectNodeWidth;
    const h = WorkbenchGeometry.projectNodeHeight;
    const gap = 28.0;

    final candidates = <Rect>[];
    if (preferred != null) {
      candidates.add(preferred);
    }

    // Centroid of connected component anchors
    double avgX = 0;
    double avgY = 0;
    if (connectedCompRects.isNotEmpty) {
      for (final cr in connectedCompRects) {
        avgX += cr.center.dx;
        avgY += cr.center.dy;
      }
      avgX /= connectedCompRects.length;
      avgY /= connectedCompRects.length;
      candidates.add(Rect.fromLTWH(avgX - w / 2, avgY - h / 2, w, h));
    }

    // Generate candidates around ALL 4 sides (left, right, above, below) of every associated rack
    for (final rid in associatedRackIds) {
      final rr = rackRects[rid];
      if (rr == null) continue;
      final cy = connectedCompRects.isNotEmpty
          ? avgY.clamp(rr.top + 8, rr.bottom - h - 8)
          : rr.center.dy - h / 2;
      final cx = (rr.center.dx - w / 2);

      // Left side of rack (supports negative X cleanly!)
      candidates.add(Rect.fromLTWH(rr.left - w - gap, cy, w, h));
      candidates.add(Rect.fromLTWH(rr.left - w - gap, rr.top + 24, w, h));
      candidates.add(Rect.fromLTWH(rr.left - w - gap, rr.bottom - h - 18, w, h));

      // Right side of rack
      candidates.add(Rect.fromLTWH(rr.right + gap, cy, w, h));
      candidates.add(Rect.fromLTWH(rr.right + gap, rr.top + 24, w, h));
      candidates.add(Rect.fromLTWH(rr.right + gap, rr.bottom - h - 18, w, h));

      // Above & below rack
      candidates.add(Rect.fromLTWH(cx, rr.top - h - gap, w, h));
      candidates.add(Rect.fromLTWH(cx, rr.bottom + gap, w, h));
      candidates.add(Rect.fromLTWH(rr.left, rr.bottom + gap, w, h));
      candidates.add(Rect.fromLTWH(rr.right - w, rr.bottom + gap, w, h));
    }

    // Fallback ring if no associated rack
    if (candidates.isEmpty) {
      candidates.add(Rect.fromLTWH(coreEnvelope.right + gap, coreEnvelope.top + 40, w, h));
    }

    final unrelatedRacks = [
      for (final e in rackRects.entries)
        if (!associatedRackIds.contains(e.key)) e.value,
    ];

    Rect? bestRect;
    var bestCost = double.infinity;

    bool isClear(Rect r) {
      final padded = r.inflate(nodeMargin * 0.55);
      for (final o in obstacles) {
        if (padded.overlaps(o)) return false;
      }
      return true;
    }

    for (final c in candidates) {
      if (!isClear(c)) continue;

      var cost = 0.0;
      final cc = c.center;

      // Connection length cost
      for (final cr in connectedCompRects) {
        cost += (cr.center - cc).distance * wDistance;
        // Unrelated rack intersection penalty
        for (final ur in unrelatedRacks) {
          if (_segmentIntersectsRect(cr.center, cc, ur.deflate(4))) {
            cost += wUnrelatedRackCross;
          }
        }
        // Edge crossing penalty
        for (final pe in placedEdges) {
          if (_segmentsIntersect(cr.center, cc, pe.$1, pe.$2)) {
            cost += wEdgeCross;
          }
        }
      }

      // Prefer staying near prior preferred position if valid
      if (preferred != null) {
        cost += (preferred.center - cc).distance * wDisplacement;
      }

      // Gentle penalty for expanding far outside core rack envelope
      final expanded = coreEnvelope.expandToInclude(c);
      final deltaArea = math.max(
        0.0,
        (expanded.width * expanded.height) -
            (coreEnvelope.width * coreEnvelope.height),
      );
      cost += (deltaArea / 1000.0) * wWorkspaceExpansion;

      // Slight congestion penalty when hugging another project node
      for (final pr in placedProjectRects) {
        final d = (pr.center - cc).distance;
        if (d < 150) {
          cost += (150 - d) / 150 * wCongestion;
        }
      }

      if (cost < bestCost) {
        bestCost = cost;
        bestRect = c;
      }
    }

    if (bestRect != null) return bestRect;

    // Fallback spiral around first candidate
    return _resolveNearestFreeRect(
      candidates.first,
      obstacles,
      margin: nodeMargin,
      allowNegative: true,
    );
  }

  static bool _segmentIntersectsRect(Offset a, Offset b, Rect r) {
    if (r.contains(a) || r.contains(b)) return true;
    final tl = r.topLeft;
    final tr = r.topRight;
    final bl = r.bottomLeft;
    final br = r.bottomRight;
    return _segmentsIntersect(a, b, tl, tr) ||
        _segmentsIntersect(a, b, tr, br) ||
        _segmentsIntersect(a, b, br, bl) ||
        _segmentsIntersect(a, b, bl, tl);
  }

  static bool _segmentsIntersect(Offset a, Offset b, Offset c, Offset d) {
    double cross(Offset o, Offset p, Offset q) =>
        (p.dx - o.dx) * (q.dy - o.dy) - (p.dy - o.dy) * (q.dx - o.dx);
    final d1 = cross(c, d, a);
    final d2 = cross(c, d, b);
    final d3 = cross(a, b, c);
    final d4 = cross(a, b, d);
    return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
  }

  /// Finds the nearest collision-free rectangle around [preferred] using
  /// deterministic radial probing (minimal displacement). Supports negative
  /// coordinates when [allowNegative] is true.
  static Rect _resolveNearestFreeRect(
    Rect preferred,
    List<Rect> obstacles, {
    required double margin,
    bool allowNegative = true,
  }) {
    bool isFree(Rect r) {
      final padded = r.inflate(margin * 0.6);
      for (final o in obstacles) {
        if (padded.overlaps(o)) return false;
      }
      if (!allowNegative) {
        return r.left >= 12 && r.top >= 12;
      }
      return true;
    }

    if (isFree(preferred)) return preferred;

    final quickOffsets = <Offset>[
      Offset(0, preferred.height + margin),
      Offset(0, -(preferred.height + margin)),
      Offset(-(preferred.width * 0.6 + margin), 0),
      Offset(preferred.width * 0.6 + margin, 0),
    ];
    for (final off in quickOffsets) {
      final cand = preferred.shift(off);
      if (isFree(cand)) return cand;
    }

    for (var ring = 1; ring <= 14; ring++) {
      final stepY = ring * 44.0;
      final stepX = ring * 48.0;
      final candidates = <Offset>[
        Offset(0, stepY),
        Offset(-stepX, 0),
        Offset(stepX, 0),
        Offset(0, -stepY),
        Offset(stepX, stepY),
        Offset(-stepX, stepY),
        Offset(stepX, -stepY),
        Offset(-stepX, -stepY),
      ];
      for (final off in candidates) {
        final cand = preferred.shift(off);
        if (isFree(cand)) return cand;
      }
    }

    var lowest = preferred.top;
    for (final o in obstacles) {
      lowest = math.max(lowest, o.bottom + margin);
    }
    return Rect.fromLTWH(
      allowNegative ? preferred.left : math.max(16, preferred.left),
      lowest,
      preferred.width,
      preferred.height,
    );
  }

  /// Generates clean, relationship-aware default positions for "Auto Arrange".
  /// Unpinned project nodes are scored cleanly around their connected racks.
  static (List<RackLayout>, List<ProjectNodeLayout>) autoArrange({
    required List<HardwareComponent> components,
    required List<HardwareProject> projects,
    required List<RackLayout> existingRacks,
    List<ProjectNodeLayout> existingProjects = const [],
    bool resetPins = false,
  }) {
    final byRack = WorkbenchGeometry.groupByRack(components);
    final existingMap = {for (final r in existingRacks) r.rackId: r};
    final allRackIds = <String>{...byRack.keys, ...existingMap.keys}.toList()
      ..sort();

    final colY = [44.0, 108.0];
    final arrangedRacks = <RackLayout>[];
    final pinnedRects = <Rect>[];

    if (!resetPins) {
      for (final r in existingRacks) {
        if (r.isPinned) {
          arrangedRacks.add(r);
          pinnedRects.add(
            WorkbenchGeometry.computeRackRect(r, byRack[r.rackId]?.length ?? 0),
          );
        }
      }
    }

    for (var i = 0; i < allRackIds.length; i++) {
      final rid = allRackIds[i];
      final prev = existingMap[rid];
      if (!resetPins && prev?.isPinned == true) continue;

      final count = byRack[rid]?.length ?? 0;
      var col = colY[0] <= colY[1] ? 0 : 1;
      var x = 20.0 + col * (WorkbenchGeometry.rackWidth + rackGapX);
      var y = colY[col];
      final letter = rid.replaceFirst('rack-', '').toUpperCase();
      final fallbackName = (byRack[rid]?.isNotEmpty == true)
          ? byRack[rid]!.first.category.label
          : 'Storage';
      var rack = RackLayout(
        rackId: rid,
        code: prev?.code ?? (letter.length == 1 ? 'Rack $letter' : 'Rack'),
        name: prev?.name ?? fallbackName,
        x: x,
        y: y,
        variant: prev?.variant ?? (i % 7),
        isPinned: false,
      );
      var rect = WorkbenchGeometry.computeRackRect(rack, count);
      for (var pass = 0; pass < 12; pass++) {
        Rect? hit;
        for (final pr in pinnedRects) {
          if (rect.inflate(rackGapY * 0.4).overlaps(pr)) {
            hit = pr;
            break;
          }
        }
        if (hit == null) break;
        y = hit.bottom + rackGapY;
        rack = rack.copyWith(y: y);
        rect = WorkbenchGeometry.computeRackRect(rack, count);
      }
      arrangedRacks.add(rack);
      colY[col] = math.max(colY[col], rect.bottom + rackGapY);
    }

    // Run relationship-aware placement pass with NO preferred positions for unpinned projects
    final pinnedOnly = resetPins
        ? const <ProjectNodeLayout>[]
        : existingProjects.where((p) => p.isPinned).toList();
    final solved = compute(
      components: components,
      projects: projects,
      preferredRacks: arrangedRacks,
      preferredProjectNodes: pinnedOnly,
      userAnnotations: const [],
      pendingOrders: const [],
    );

    final arrangedProjects = <ProjectNodeLayout>[];
    for (final p in projects) {
      final existing = existingProjects
          .where((n) => n.projectId == p.id)
          .firstOrNull;
      if (!resetPins && existing?.isPinned == true) {
        arrangedProjects.add(existing!);
      } else if (solved.projectRects.containsKey(p.id)) {
        final r = solved.projectRects[p.id]!;
        arrangedProjects.add(ProjectNodeLayout(
          projectId: p.id,
          x: r.left,
          y: r.top,
          isPinned: false,
        ));
      }
    }

    return (arrangedRacks, arrangedProjects);
  }
}

class _IncomingAgg {
  int qty = 0;
  final List<String> orderIds = [];
  DateTime? earliestEta;
}
