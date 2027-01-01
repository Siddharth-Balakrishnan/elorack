import 'package:flutter/material.dart';
import '../../../core/assets/hardware_illustration.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../core/theme/obsidian_typography.dart';
import '../../../core/widgets/organic_surface.dart';
import '../../../core/widgets/stock_indicator.dart';
import '../../../models/hardware_component.dart';
import '../../../models/hardware_project.dart';
import '../../../models/workbench_layout.dart';
import '../canvas/workbench_geometry.dart';

enum CanvasLod { overview, normal, detailed }

/// Organic sculpted storage rack region sitting on the infinite Vault canvas.
class VaultRackRegion extends StatelessWidget {
  final RackLayout rack;
  final List<HardwareComponent> components;
  final CanvasLod lod;
  final bool isArrangeMode;
  final String? highlightedComponentId;
  final String? selectedComponentId;
  final ValueChanged<HardwareComponent> onComponentTap;
  final ValueChanged<HardwareComponent> onComponentLongPress;

  const VaultRackRegion({
    super.key,
    required this.rack,
    required this.components,
    required this.lod,
    required this.isArrangeMode,
    this.highlightedComponentId,
    this.selectedComponentId,
    required this.onComponentTap,
    required this.onComponentLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final rect = WorkbenchGeometry.computeRackRect(rack, components.length);
    final totalAvail = components.fold(0, (s, c) => s + c.availableQuantity);
    final lowCount =
        components.where((c) => c.isLowStock || c.isOutOfStock).length;

    return SizedBox(
      width: rect.width,
      height: rect.height,
      child: OrganicSurface(
        variant: rack.variant,
        color: rack.variant.isEven
            ? ObsidianColors.rackSurface
            : ObsidianColors.rackSurfaceAlt,
        borderColor: isArrangeMode
            ? ObsidianColors.sand.withValues(alpha: 0.72)
            : ObsidianColors.outlineSubtle.withValues(alpha: 0.9),
        waveAmplitude: 7.5,
        cornerRadius: 34,
        padding: EdgeInsets.zero,
        child: Stack(
          children: [
            // Rack identifier + title + short warm-sand underline
            Positioned(
              left: 20,
              top: 16,
              right: 20,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rack.code,
                          style: ObsidianTypography.sans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: ObsidianColors.textMuted,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          rack.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.sans(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 24,
                          height: 2,
                          decoration: BoxDecoration(
                            color: ObsidianColors.sand.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (lod == CanvasLod.overview) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: lowCount > 0
                            ? ObsidianColors.coralTint
                            : ObsidianColors.sageTint,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        lowCount > 0
                            ? '$lowCount low'
                            : '$totalAvail avail',
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: lowCount > 0
                              ? ObsidianColors.coral
                              : ObsidianColors.sage,
                        ),
                      ),
                    ),
                  ] else if (isArrangeMode)
                    const Icon(
                      Icons.drag_indicator_rounded,
                      size: 18,
                      color: ObsidianColors.sand,
                    ),
                ],
              ),
            ),

            // Components inside this physical rack
            for (var i = 0; i < components.length; i++)
              Positioned(
                left: WorkbenchGeometry.componentOffsetInRack(i).dx,
                top: WorkbenchGeometry.componentOffsetInRack(i).dy,
                width: WorkbenchGeometry.rackWidth -
                    WorkbenchGeometry.rackInnerPadX * 2,
                height: WorkbenchGeometry.componentRowHeight,
                child: VaultComponentNode(
                  component: components[i],
                  lod: lod,
                  isHighlighted:
                      components[i].id == highlightedComponentId ||
                      components[i].id == selectedComponentId,
                  onTap: () => onComponentTap(components[i]),
                  onLongPress: () => onComponentLongPress(components[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Individual hardware object sitting naturally on a rack region
/// (no boxed thumbnail wells, semantic zoom support, quiet healthy state).
class VaultComponentNode extends StatelessWidget {
  final HardwareComponent component;
  final CanvasLod lod;
  final bool isHighlighted;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const VaultComponentNode({
    super.key,
    required this.component,
    required this.lod,
    required this.isHighlighted,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final comp = component;
    final loc = AppTypography.formatLocation(comp.physicalLocation);
    final isLow = comp.isLowStock || comp.isOutOfStock;

    return Semantics(
      button: true,
      label:
          '${comp.name}, ${comp.availableQuantity} of ${comp.totalQuantity} available, $loc',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          onLongPress: onLongPress,
          splashColor: ObsidianColors.sand.withValues(alpha: 0.08),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: isHighlighted
                  ? ObsidianColors.sand.withValues(alpha: 0.08)
                  : Colors.transparent,
              border: isHighlighted
                  ? Border.all(
                      color: ObsidianColors.sand.withValues(alpha: 0.85),
                      width: 1.4,
                    )
                  : null,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Studio hardware illustration sitting cleanly on the dark rack surface
                HardwareIllustration(
                  component: comp,
                  size: lod == CanvasLod.overview ? 86 : 98,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: lod == CanvasLod.overview
                      ? _buildOverviewMeta(comp, isLow)
                      : _buildNormalMeta(comp, loc, isLow),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewMeta(HardwareComponent comp, bool isLow) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          comp.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ObsidianTypography.sans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.textPrimary,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        SegmentedStockBar(
          available: comp.availableQuantity,
          total: comp.totalQuantity,
          isLowStock: comp.isLowStock,
          isOutOfStock: comp.isOutOfStock,
        ),
        if (isLow) ...[
          const SizedBox(height: 4),
          Text(
            comp.isOutOfStock ? 'Out of stock' : 'Low stock',
            style: ObsidianTypography.sans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: comp.isOutOfStock
                  ? ObsidianColors.coral
                  : ObsidianColors.amber,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNormalMeta(HardwareComponent comp, String loc, bool isLow) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          comp.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ObsidianTypography.sans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.textPrimary,
            height: 1.12,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          comp.sku,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ObsidianTypography.mono(
            fontSize: 10.5,
            color: ObsidianColors.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              '${comp.availableQuantity}',
              style: ObsidianTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: comp.isOutOfStock
                    ? ObsidianColors.coral
                    : ObsidianColors.textPrimary,
              ),
            ),
            Text(
              ' / ${comp.totalQuantity}',
              style: ObsidianTypography.mono(
                fontSize: 11.5,
                color: ObsidianColors.textMuted,
              ),
            ),
            const SizedBox(width: 8),
            SegmentedStockBar(
              available: comp.availableQuantity,
              total: comp.totalQuantity,
              segmentWidth: 6.5,
              segmentHeight: 6,
              gap: 2.5,
              isLowStock: comp.isLowStock,
              isOutOfStock: comp.isOutOfStock,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          loc,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ObsidianTypography.mono(
            fontSize: 10.5,
            color: ObsidianColors.textSecondary,
          ),
        ),
        if (isLow) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 13,
                color: comp.isOutOfStock
                    ? ObsidianColors.coral
                    : ObsidianColors.amber,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  comp.isOutOfStock
                      ? 'Out of stock'
                      : 'Low stock · min ${comp.lowStockThreshold}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: comp.isOutOfStock
                        ? ObsidianColors.coral
                        : ObsidianColors.amber,
                  ),
                ),
              ),
            ],
          ),
        ] else if (lod == CanvasLod.detailed && comp.inUseQuantity > 0) ...[
          const SizedBox(height: 3),
          Text(
            '${AppTypography.units(comp.inUseQuantity)} allocated',
            style: ObsidianTypography.mono(
              fontSize: 10,
              color: ObsidianColors.sage,
            ),
          ),
        ],
      ],
    );
  }
}

/// Compact rounded graphite project node linked via live sage Bézier splines.
class VaultProjectNode extends StatelessWidget {
  final HardwareProject project;
  final bool isSelected;
  final bool isArrangeMode;
  final bool isPinned;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const VaultProjectNode({
    super.key,
    required this.project,
    this.isSelected = false,
    this.isArrangeMode = false,
    this.isPinned = false,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final partTypes = project.distinctPartTypesCount;
    return Semantics(
      button: true,
      label:
          '${project.name}, ${AppTypography.partTypes(partTypes)}, ${project.status.label}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: WorkbenchGeometry.projectNodeWidth,
          height: WorkbenchGeometry.projectNodeHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: ObsidianColors.surfacePrimary.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isArrangeMode
                  ? ObsidianColors.sand
                  : isSelected
                      ? ObsidianColors.sageBright
                      : ObsidianColors.sageBorder.withValues(alpha: 0.78),
              width: isSelected || isArrangeMode ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.36),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: ObsidianColors.sageTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  project.icon,
                  size: 18,
                  color: ObsidianColors.sage,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ObsidianTypography.sans(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${AppTypography.partTypes(partTypes)} · ${project.status.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ObsidianTypography.sans(
                        fontSize: 10.5,
                        color: ObsidianColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              if (isPinned)
                const Padding(
                  padding: EdgeInsets.only(right: 3),
                  child: Icon(
                    Icons.push_pin_rounded,
                    size: 12,
                    color: ObsidianColors.sand,
                  ),
                ),
              const Icon(
                Icons.north_east_rounded,
                size: 15,
                color: ObsidianColors.sage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
