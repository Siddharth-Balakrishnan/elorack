import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../models/hardware_component.dart';
import '../../../models/hardware_project.dart';
import '../../../models/workbench_layout.dart';

/// Shared geometry metrics so racks, component nodes, project nodes,
/// connection splines, and the minimap all derive from ONE source of truth.
class WorkbenchGeometry {
  WorkbenchGeometry._();

  static const double rackWidth = 286.0;
  static const double rackHeaderHeight = 64.0;
  static const double rackBottomPadding = 22.0;
  static const double rackInnerPadX = 14.0;
  static const double componentRowHeight = 128.0;
  static const double componentRowGap = 10.0;

  static const double projectNodeWidth = 216.0;
  static const double projectNodeHeight = 56.0;

  static const double canvasMargin = 96.0;

  /// Computes exact dynamic rack rectangle accommodating all member components.
  static Rect computeRackRect(RackLayout rack, int componentCount) {
    final rows = math.max(1, componentCount);
    final bodyH = rows * componentRowHeight + (rows - 1) * componentRowGap;
    final h = rackHeaderHeight + bodyH + rackBottomPadding;
    return Rect.fromLTWH(rack.x, rack.y, rackWidth, h);
  }

  /// Computes the local top-left of component [indexInRack] inside its rack.
  static Offset componentOffsetInRack(int indexInRack) {
    return Offset(
      rackInnerPadX,
      rackHeaderHeight + indexInRack * (componentRowHeight + componentRowGap),
    );
  }

  /// Computes the world-space rectangle for a component node.
  static Rect computeComponentRect(RackLayout rack, int indexInRack) {
    final local = componentOffsetInRack(indexInRack);
    return Rect.fromLTWH(
      rack.x + local.dx,
      rack.y + local.dy,
      rackWidth - rackInnerPadX * 2,
      componentRowHeight,
    );
  }

  /// Computes the world-space rectangle for a project node.
  static Rect computeProjectRect(ProjectNodeLayout node) {
    return Rect.fromLTWH(
      node.x,
      node.y,
      projectNodeWidth,
      projectNodeHeight,
    );
  }

  /// Computes bounding world canvas size containing all racks, projects, and notes.
  static Size computeWorldSize({
    required Map<String, Rect> rackRects,
    required Map<String, Rect> projectRects,
    required List<WorkbenchAnnotation> annotations,
  }) {
    var maxX = 960.0;
    var maxY = 920.0;
    for (final r in rackRects.values) {
      maxX = math.max(maxX, r.right + canvasMargin);
      maxY = math.max(maxY, r.bottom + canvasMargin);
    }
    for (final p in projectRects.values) {
      maxX = math.max(maxX, p.right + canvasMargin);
      maxY = math.max(maxY, p.bottom + canvasMargin);
    }
    for (final a in annotations) {
      maxX = math.max(maxX, a.x + 180 + canvasMargin);
      maxY = math.max(maxY, a.y + 120 + canvasMargin);
    }
    return Size(maxX, maxY);
  }

  /// Groups inventory components by their authoritative physical rack ID.
  static Map<String, List<HardwareComponent>> groupByRack(
    List<HardwareComponent> components,
  ) {
    final map = <String, List<HardwareComponent>>{};
    for (final c in components) {
      map.putIfAbsent(c.effectiveRackId, () => []).add(c);
    }
    return map;
  }

  /// Live connection descriptors derived exclusively from actual project allocations.
  static List<AllocationEdge> buildAllocationEdges({
    required List<HardwareProject> projects,
    required Map<String, Rect> componentRects,
    required Map<String, Rect> projectRects,
  }) {
    final edges = <AllocationEdge>[];
    for (final project in projects) {
      final pRect = projectRects[project.id];
      if (pRect == null) continue;
      // Aggregate multiple allocations of same component inside one project
      final aggregated = <String, int>{};
      for (final a in project.allocations) {
        if (a.quantity > 0) {
          aggregated[a.componentId] =
              (aggregated[a.componentId] ?? 0) + a.quantity;
        }
      }
      for (final entry in aggregated.entries) {
        final cRect = componentRects[entry.key];
        if (cRect == null) continue;
        edges.add(AllocationEdge(
          componentId: entry.key,
          projectId: project.id,
          quantity: entry.value,
          sourceRect: cRect,
          targetRect: pRect,
          isArchived: project.status == ProjectStatus.archived,
        ));
      }
    }
    return edges;
  }
}

class AllocationEdge {
  final String componentId;
  final String projectId;
  final int quantity;
  final Rect sourceRect;
  final Rect targetRect;
  final bool isArchived;

  const AllocationEdge({
    required this.componentId,
    required this.projectId,
    required this.quantity,
    required this.sourceRect,
    required this.targetRect,
    this.isArchived = false,
  });
}
