import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../core/widgets/studio_selectors.dart';
import '../../models/hardware_component.dart';
import '../../models/hardware_project.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../widgets/checkout_mode_sheet.dart';
import '../../widgets/return_part_sheet.dart';
import '../../widgets/status_badge.dart';

class ProjectProfileScreen extends StatelessWidget {
  final String projectId;

  const ProjectProfileScreen({
    super.key,
    required this.projectId,
  });

  void _showProgressDialog(BuildContext context, HardwareProject proj) {
    int percent = proj.completionPercent;
    int health = proj.healthScore;
    ProjectStatus status = proj.status;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Update Project Status'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                proj.name,
                style: ObsidianTypography.sans(
                  fontWeight: FontWeight.w600,
                  color: ObsidianColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              StudioChipSelector<ProjectStatus>(
                value: status,
                options: ProjectStatus.values
                    .map((s) => StudioOption(
                          value: s,
                          label: s.label,
                          color: ObsidianColors.sage,
                        ))
                    .toList(),
                onChanged: (s) => setDialogState(() => status = s),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Completion', style: TextStyle(fontSize: 13)),
                  Text(
                    '$percent%',
                    style: ObsidianTypography.mono(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.sage,
                    ),
                  ),
                ],
              ),
              Slider(
                value: percent.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (v) => setDialogState(() => percent = v.toInt()),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                await context.read<ProjectProvider>().updateProgress(
                      proj.id,
                      percent,
                      health,
                      status,
                    );
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Project progress updated.')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, HardwareProject proj) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Delete "${proj.name}"? Any checked-out hardware (${AppTypography.units(proj.totalAllocatedQuantity)}) will be returned to Vault inventory.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final inv = context.read<InventoryProvider>();
              await context.read<ProjectProvider>().deleteProject(proj.id, inv);
              if (ctx.mounted) {
                Navigator.pop(ctx);
                context.pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Deleted ${proj.name}.')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ObsidianColors.coralTint,
              foregroundColor: ObsidianColors.coral,
            ),
            child: const Text('Delete & Return'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projectProvider = context.watch<ProjectProvider>();
    final inventory = context.watch<InventoryProvider>();
    final proj = projectProvider.getProjectById(projectId);

    if (proj == null) {
      return Scaffold(
        backgroundColor: ObsidianColors.canvas,
        body: StudioBackground(
          child: SafeArea(
            child: Column(
              children: [
                const StudioHeader(showHatch: true, showActions: false),
                StudioSubHeader(
                  title: 'Project Profile',
                  onBack: () => context.pop(),
                ),
                const Expanded(
                  child: Center(child: Text('Project not found')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final resolvedPairs = <(ProjectAllocation, HardwareComponent)>[];
    for (final a in proj.allocations) {
      final c = inventory.getComponentById(a.componentId);
      if (c != null && a.quantity > 0) {
        resolvedPairs.add((a, c));
      }
    }

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: proj.name,
                titleFontSize: 22,
                onBack: () => context.pop(),
                trailing: PopupMenuButton<String>(
                  icon: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceSecondary,
                      shape: BoxShape.circle,
                      border: Border.all(color: ObsidianColors.outline),
                    ),
                    child: const Icon(
                      Icons.more_horiz_rounded,
                      color: ObsidianColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  onSelected: (val) async {
                    switch (val) {
                      case 'edit':
                        context.push('/project/${proj.id}/edit');
                        break;
                      case 'progress':
                        _showProgressDialog(context, proj);
                        break;
                      case 'vault':
                        context
                            .read<WorkbenchProvider>()
                            .requestFocusProject(proj.id);
                        context.go('/');
                        break;
                      case 'archive':
                        await context
                            .read<ProjectProvider>()
                            .archiveProject(proj.id);
                        break;
                      case 'delete':
                        _showDeleteDialog(context, proj);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit Project')),
                    const PopupMenuItem(
                        value: 'progress', child: Text('Update Progress')),
                    const PopupMenuItem(
                        value: 'vault', child: Text('Locate on Vault')),
                    if (proj.status != ProjectStatus.archived)
                      const PopupMenuItem(
                          value: 'archive', child: Text('Archive Project')),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Project',
                        style: TextStyle(color: ObsidianColors.coral),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    4,
                    ObsidianTokens.pagePaddingH,
                    128 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    // Hero summary card
                    OrganicSurface(
                      variant: 1,
                      color: ObsidianColors.surfacePrimary,
                      borderColor: ObsidianColors.outlineSubtle,
                      cornerRadius: 26,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: ObsidianColors.heroBlob,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Center(
                                  child: proj.heroAssetId != null
                                      ? HardwareIllustration.byAssetId(
                                          assetId: proj.heroAssetId!,
                                          size: 56,
                                        )
                                      : Icon(
                                          proj.icon,
                                          size: 28,
                                          color: ObsidianColors.sage,
                                        ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        StatusBadge(
                                          label: proj.status.label,
                                          icon: proj.status.icon,
                                          textColor: proj.status.color,
                                          backgroundColor: proj.status.badgeBg,
                                          borderColor: ObsidianColors.outline,
                                        ),
                                        StatusBadge(
                                          label: '${proj.priority.label} Priority',
                                          icon: Icons.flag_rounded,
                                          textColor: proj.priority.color,
                                          backgroundColor: proj.priority.color
                                              .withValues(alpha: 0.14),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    if (proj.targetDate != null)
                                      Text(
                                        'Target ${DateFormat('MMM d, y').format(proj.targetDate!)}',
                                        style: ObsidianTypography.mono(
                                          fontSize: 11.5,
                                          color: ObsidianColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            proj.description,
                            style: ObsidianTypography.sans(
                              fontSize: 13.5,
                              color: ObsidianColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: proj.completionPercent / 100.0,
                                    minHeight: 7,
                                    backgroundColor:
                                        ObsidianColors.surfaceElevated,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      ObsidianColors.sage,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${proj.completionPercent}%',
                                style: ObsidianTypography.mono(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: ObsidianColors.sage,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Divider(height: 1),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _stat(
                                'PART TYPES',
                                '${proj.distinctPartTypesCount}',
                                ObsidianColors.textPrimary,
                              ),
                              _vDivider(),
                              _stat(
                                'UNITS HELD',
                                '${proj.totalAllocatedQuantity}',
                                ObsidianColors.sage,
                              ),
                            ],
                          ),
                          if (proj.teamMembers.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            const Divider(height: 1),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: proj.teamMembers
                                  .map(
                                    (m) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ObsidianColors.surfaceSecondary,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: ObsidianColors.outline,
                                        ),
                                      ),
                                      child: Text(
                                        m,
                                        style: ObsidianTypography.sans(
                                          fontSize: 11.5,
                                          color: ObsidianColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Compact Project-centered Relationship Graph
                    if (resolvedPairs.isNotEmpty) ...[
                      Row(
                        children: [
                          Text(
                            'Allocation Graph',
                            style: ObsidianTypography.sans(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              context
                                  .read<WorkbenchProvider>()
                                  .requestFocusProject(proj.id);
                              context.go('/');
                            },
                            icon: const Icon(Icons.my_location_rounded, size: 15),
                            label: const Text('On Vault'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _ProjectAllocationGraph(
                        project: proj,
                        pairs: resolvedPairs,
                        onComponentTap: (comp) =>
                            context.push('/component/${comp.id}'),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Held Components List
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Checked-Out Hardware',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.sans(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${AppTypography.partTypes(proj.distinctPartTypesCount)} · ${AppTypography.units(proj.totalAllocatedQuantity)}',
                          style: ObsidianTypography.mono(
                            fontSize: 11.5,
                            color: ObsidianColors.sage,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (resolvedPairs.isEmpty)
                      StudioCard(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 36,
                              color: ObsidianColors.textMuted,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No hardware allocated yet',
                              style: ObsidianTypography.sans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ObsidianColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Check out sensors, MCUs, or actuators to this build.',
                              style: ObsidianTypography.sans(
                                fontSize: 12.5,
                                color: ObsidianColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      StudioCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: resolvedPairs.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, idx) {
                            final (alloc, comp) = resolvedPairs[idx];
                            final loc = AppTypography.formatLocation(
                                comp.physicalLocation);
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => context.push('/component/${comp.id}'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  children: [
                                    HardwareIllustration(
                                      component: comp,
                                      size: 46,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            comp.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ObsidianTypography.sans(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: ObsidianColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '$loc · ${comp.sku}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ObsidianTypography.mono(
                                              fontSize: 11,
                                            ),
                                          ),
                                          if (alloc.note != null &&
                                              alloc.note!.isNotEmpty)
                                            Text(
                                              alloc.note!,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: ObsidianTypography.sans(
                                                fontSize: 11,
                                                color: ObsidianColors.sand,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ObsidianColors.surfaceElevated,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '×${alloc.quantity}',
                                        style: ObsidianTypography.mono(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: ObsidianColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    IconButton(
                                      onPressed: () => ReturnPartSheet.show(
                                        context,
                                        component: comp,
                                        project: proj,
                                        allocatedQuantity: alloc.quantity,
                                      ),
                                      icon: const Icon(
                                        Icons.keyboard_return_rounded,
                                        size: 18,
                                      ),
                                      tooltip: 'Return part to Vault',
                                      style: IconButton.styleFrom(
                                        backgroundColor: ObsidianColors.sageTint,
                                        foregroundColor: ObsidianColors.sage,
                                        minimumSize: const Size(38, 38),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final mode = await CheckoutModeSheet.show(
            context,
            projectName: proj.name,
          );
          if (mode == null || !context.mounted) return;
          if (mode == CheckoutMode.single) {
            context.push('/checkout?projectId=${proj.id}');
          } else {
            context.push('/checkout/batch?projectId=${proj.id}');
          }
        },
        backgroundColor: ObsidianColors.sageFill,
        foregroundColor: ObsidianColors.textPrimary,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: ObsidianColors.sageBorder, width: 1),
        ),
        icon: const Icon(Icons.add_rounded, size: 20),
        label: Text(
          'Checkout Part',
          style: ObsidianTypography.sans(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, Color color) => Expanded(
        child: Column(
          children: [
            Text(
              label,
              style: ObsidianTypography.sans(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: ObsidianColors.textMuted,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: ObsidianTypography.mono(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      );

  Widget _vDivider() => Container(
        width: 1,
        height: 28,
        color: ObsidianColors.outlineSubtle,
      );
}

class _ProjectAllocationGraph extends StatelessWidget {
  final HardwareProject project;
  final List<(ProjectAllocation, HardwareComponent)> pairs;
  final ValueChanged<HardwareComponent> onComponentTap;

  const _ProjectAllocationGraph({
    required this.project,
    required this.pairs,
    required this.onComponentTap,
  });

  @override
  Widget build(BuildContext context) {
    final count = pairs.length;
    // Content-responsive graph height: compact for 1-2 parts, taller for larger projects (R03 §13.2)
    final graphHeight = count <= 1
        ? 104.0
        : count == 2
            ? 124.0
            : 210.0;

    return Container(
      height: graphHeight,
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ObsidianColors.outlineSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final center = count <= 2
              ? Offset(count == 1 ? w * 0.28 : w / 2, h / 2)
              : Offset(w / 2, h / 2);

          final nodeCenters = <Offset>[];
          if (count == 1) {
            nodeCenters.add(Offset(w * 0.72, h / 2));
          } else if (count == 2) {
            nodeCenters.add(Offset(w * 0.17, h / 2));
            nodeCenters.add(Offset(w * 0.83, h / 2));
          } else {
            final rx = math.min(w * 0.34, 128.0);
            final ry = math.min(h * 0.33, 68.0);
            for (var i = 0; i < count; i++) {
              final angle = -math.pi / 2 + (i * 2 * math.pi / count);
              nodeCenters.add(Offset(
                center.dx + math.cos(angle) * rx,
                center.dy + math.sin(angle) * ry,
              ));
            }
          }

          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RadialGraphPainter(
                    center: center,
                    targets: nodeCenters,
                  ),
                ),
              ),
              // Center project hub
              Positioned(
                left: center.dx - 54,
                top: center.dy - 22,
                width: 108,
                height: 44,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: ObsidianColors.sageTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: ObsidianColors.sageBorder),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    project.name,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: ObsidianTypography.sans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.sageBright,
                      height: 1.05,
                    ),
                  ),
                ),
              ),
              // Orbiting component nodes
              for (var i = 0; i < count; i++)
                Positioned(
                  left: nodeCenters[i].dx - 40,
                  top: nodeCenters[i].dy - 28,
                  width: 80,
                  height: 56,
                  child: GestureDetector(
                    onTap: () => onComponentTap(pairs[i].$2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: ObsidianColors.surfaceElevated,
                            shape: BoxShape.circle,
                            border: Border.all(color: ObsidianColors.outline),
                          ),
                          child: Center(
                            child: HardwareIllustration(
                              component: pairs[i].$2,
                              size: 30,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: ObsidianColors.canvas.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '×${pairs[i].$1.quantity}',
                            style: ObsidianTypography.mono(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _RadialGraphPainter extends CustomPainter {
  final Offset center;
  final List<Offset> targets;

  const _RadialGraphPainter({required this.center, required this.targets});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ObsidianColors.sage.withValues(alpha: 0.55)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final t in targets) {
      canvas.drawLine(center, t, p);
      canvas.drawCircle(t, 2.5, Paint()..color = ObsidianColors.sage);
    }
  }

  @override
  bool shouldRepaint(covariant _RadialGraphPainter old) =>
      old.center != center || old.targets != targets;
}
