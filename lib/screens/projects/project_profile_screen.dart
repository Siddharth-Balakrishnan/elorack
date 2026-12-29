import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/hardware_project.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';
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
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<ProjectStatus>(
                initialValue: status,
                decoration: const InputDecoration(
                  labelText: 'Status',
                ),
                items: ProjectStatus.values
                    .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                    .toList(),
                onChanged: (s) => setDialogState(() => status = s ?? status),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Completion', style: TextStyle(fontSize: 13)),
                  Text(
                    '$percent%',
                    style: AppTypography.tabular(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Health Score', style: TextStyle(fontSize: 13)),
                  Text(
                    '$health / 100',
                    style: AppTypography.tabular(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              Slider(
                value: health.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                activeColor: AppColors.success,
                onChanged: (v) => setDialogState(() => health = v.toInt()),
              ),
            ],
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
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
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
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
          'Are you sure you want to delete "${proj.name}"? Any checked-out hardware (${AppTypography.units(proj.totalAllocatedQuantity)}) will be returned to EloRack.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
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
              backgroundColor: AppColors.danger,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text('Delete & Return Stock'),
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
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Project Profile')),
        body: const Center(child: Text('Project not found')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Project Profile'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Project',
            onPressed: () => context.push('/project/${proj.id}/edit'),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (val) {
              if (val == 'progress') {
                _showProgressDialog(context, proj);
              } else if (val == 'delete') {
                _showDeleteDialog(context, proj);
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'progress',
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 17, color: AppColors.primary),
                    SizedBox(width: 10),
                    Text('Update Progress & Health'),
                  ],
                ),
              ),
              PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline_rounded, size: 17, color: AppColors.danger),
                    SizedBox(width: 10),
                    Text('Delete Project', style: TextStyle(color: AppColors.danger)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: GlassBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
          children: [
            // Flattened Header Card
            GlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          proj.icon,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  label: proj.status.label,
                                  textColor: proj.status.color,
                                  backgroundColor: proj.status.badgeBg,
                                ),
                                const SizedBox(width: 6),
                                StatusBadge(
                                  label: '${proj.priority.label} Priority',
                                  textColor: proj.priority == ProjectPriority.high
                                      ? AppColors.dangerDark
                                      : proj.priority == ProjectPriority.medium
                                          ? AppColors.warningDark
                                          : AppColors.textSecondary,
                                  backgroundColor: proj.priority == ProjectPriority.high
                                      ? AppColors.dangerBadge
                                      : proj.priority == ProjectPriority.medium
                                          ? AppColors.warningBadge
                                          : AppColors.surfaceMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              proj.name,
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              'Created ${DateFormat('MMM d, y').format(proj.createdAt)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textTertiary,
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
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // Flattened single metadata row separated by vertical hairline
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'TEAM',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textTertiary,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (proj.teamMembers.isEmpty)
                              const Text(
                                'Unassigned',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              )
                            else
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: proj.teamMembers.map((m) {
                                  final initial = m.isNotEmpty ? m[0].toUpperCase() : '?';
                                  return Tooltip(
                                    message: m,
                                    child: CircleAvatar(
                                      radius: 12,
                                      backgroundColor: AppColors.primaryLight,
                                      child: Text(
                                        initial,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 36,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        color: AppColors.border,
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: () => _showProgressDialog(context, proj),
                          borderRadius: BorderRadius.circular(8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'PROGRESS',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textTertiary,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  Icon(
                                    Icons.edit_outlined,
                                    size: 13,
                                    color: AppColors.textTertiary,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Text(
                                    '${proj.completionPercent}%',
                                    style: AppTypography.tabular(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Health ${proj.healthScore}',
                                    style: AppTypography.tabular(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Checked-Out Hardware Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Checked-Out Hardware (${proj.allocations.length})',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  AppTypography.units(proj.totalAllocatedQuantity),
                  style: AppTypography.tabular(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (proj.allocations.isEmpty)
              const GlassCard(
                borderRadius: 14,
                padding: EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 36,
                      color: AppColors.textTertiary,
                    ),
                    SizedBox(height: 8),
                    Text(
                      'No hardware allocated yet',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Check out sensors, MCUs, or actuators to this build',
                      style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                    ),
                  ],
                ),
              )
            else
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: proj.allocations.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final alloc = proj.allocations[index];
                    final comp = inventory.getComponentById(alloc.componentId);

                    if (comp == null) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Unknown component (${alloc.componentId}) ×${alloc.quantity}',
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }

                    final loc = AppTypography.formatLocation(comp.physicalLocation);

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: comp.category.badgeBg,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              comp.category.icon,
                              color: comp.category.color,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  comp.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // Single-line monospace location · SKU with ellipsis
                                Text(
                                  '$loc · ${comp.sku}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.mono(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              '×${alloc.quantity}',
                              style: AppTypography.tabular(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () {
                              ReturnPartSheet.show(
                                context,
                                component: comp,
                                project: proj,
                                allocatedQuantity: alloc.quantity,
                              );
                            },
                            icon: const Icon(Icons.keyboard_return_rounded, size: 18),
                            tooltip: 'Return part to vault',
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.successBadge,
                              foregroundColor: AppColors.successDark,
                              minimumSize: const Size(34, 34),
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/checkout?projectId=${proj.id}'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text(
          'Checkout Part',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
