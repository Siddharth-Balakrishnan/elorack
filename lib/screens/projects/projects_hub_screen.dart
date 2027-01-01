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
import '../../core/widgets/studio_doodles.dart';
import '../../models/hardware_component.dart';
import '../../models/hardware_project.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../widgets/low_stock_sheet.dart';
import '../../widgets/quick_add_sheet.dart';

class ProjectsHubScreen extends StatefulWidget {
  const ProjectsHubScreen({super.key});

  @override
  State<ProjectsHubScreen> createState() => _ProjectsHubScreenState();
}

class _ProjectsHubScreenState extends State<ProjectsHubScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _confirmDeleteProject(BuildContext context, HardwareProject proj) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Project?'),
        content: Text(
          'Delete "${proj.name}"? Any active allocations (${AppTypography.units(proj.totalAllocatedQuantity)}) will be safely returned to Vault stock.',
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
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Deleted ${proj.name} and returned stock.'),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ObsidianColors.coralTint,
              foregroundColor: ObsidianColors.coral,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  HardwareComponent? _representativeComponent(
      HardwareProject proj, InventoryProvider inv) {
    for (final alloc in proj.allocations) {
      final comp = inv.getComponentById(alloc.componentId);
      if (comp != null) return comp;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final projectProvider = context.watch<ProjectProvider>();
    final inventory = context.watch<InventoryProvider>();
    final settings = context.watch<SettingsProvider>();
    final lowStockCount = inventory.lowStockComponents.length;
    final filtered = projectProvider.filteredProjects;

    return StudioBackground(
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
                10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          'Projects',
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
                  const SizedBox(height: 8),

                  // Summary row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _summaryItem(
                          Icons.layers_outlined,
                          '${projectProvider.projects.length}',
                          'projects',
                        ),
                        _pipe(),
                        _summaryItem(
                          Icons.monitor_heart_outlined,
                          '${projectProvider.activeProjectsCount}',
                          'active',
                        ),
                        _pipe(),
                        _summaryItem(
                          Icons.view_in_ar_outlined,
                          '${projectProvider.totalAllocatedUnits}',
                          'units in use',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Search bar
                  TextField(
                    controller: _searchController,
                    onChanged: projectProvider.setSearchQuery,
                    style: ObsidianTypography.sans(
                      fontSize: 14,
                      color: ObsidianColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      fillColor:
                          ObsidianColors.surfaceSecondary.withValues(alpha: 0.9),
                      hintText: 'Search projects...',
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: ObsidianColors.textMuted,
                        size: 20,
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              color: ObsidianColors.textSecondary,
                              onPressed: () {
                                _searchController.clear();
                                projectProvider.setSearchQuery('');
                              },
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),

            // Horizontally scrollable status filters with real matching counts
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: ObsidianTokens.pagePaddingH,
                ),
                children: [
                  _buildFilterPill(
                    label: 'All',
                    count: projectProvider.countForStatus(null),
                    isSelected: projectProvider.statusFilter == null,
                    onTap: () => projectProvider.setStatusFilter(null),
                  ),
                  for (final st in ProjectStatus.values)
                    _buildFilterPill(
                      icon: st.icon,
                      label: st.label,
                      count: projectProvider.countForStatus(st),
                      isSelected: projectProvider.statusFilter == st,
                      onTap: () => projectProvider.setStatusFilter(st),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Scrollable Project Cards + New Project CTA + subtle maker doodles
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  2,
                  ObsidianTokens.pagePaddingH,
                  ObsidianTokens.dockClearance + 16,
                ),
                children: [
                  if (filtered.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 40,
                        horizontal: 20,
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.folder_open_rounded,
                            size: 42,
                            color: ObsidianColors.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No matching projects',
                            style: ObsidianTypography.sans(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (projectProvider.statusFilter != null ||
                              _searchController.text.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                projectProvider.clearFilters();
                              },
                              child: const Text('Clear filters'),
                            ),
                        ],
                      ),
                    )
                  else
                    for (var i = 0; i < filtered.length; i++) ...[
                      _buildProjectCard(
                        context,
                        filtered[i],
                        inventory,
                        i,
                      ),
                      const SizedBox(height: 12),
                    ],

                  const SizedBox(height: 10),

                  // Bottom CTA flanked by subtle coffee-ring stain & smiling IC chip
                  SizedBox(
                    height: 92,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        const Positioned(
                          left: -14,
                          bottom: -8,
                          child: CoffeeRingMark(size: 86, opacity: 0.42),
                        ),
                        const Positioned(
                          right: 0,
                          bottom: -4,
                          child: SmilingChipDoodle(size: 62, rotation: -0.26),
                        ),
                        SizedBox(
                          height: 52,
                          width: 224,
                          child: ElevatedButton.icon(
                            onPressed: () => context.push('/project/new'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ObsidianColors.sageFill,
                              foregroundColor: ObsidianColors.textPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 22),
                            label: Text(
                              'New Project',
                              style: ObsidianTypography.sans(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: ObsidianColors.textPrimary,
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
          ],
        ),
      ),
    );
  }

  Widget _summaryItem(IconData icon, String value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: ObsidianColors.textSecondary),
        const SizedBox(width: 6),
        Text(
          value,
          style: ObsidianTypography.sans(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: ObsidianColors.textPrimary,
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

  Widget _pipe() => Container(
        width: 1,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 11),
        color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
      );

  Widget _buildFilterPill({
    IconData? icon,
    required String label,
    required int count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: isSelected
            ? ObsidianColors.sagePill
            : ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isSelected
                    ? ObsidianColors.sagePill
                    : ObsidianColors.outline,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 14,
                    color: isSelected
                        ? ObsidianColors.textInverse
                        : ObsidianColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: ObsidianTypography.sans(
                    fontSize: 12.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? ObsidianColors.textInverse
                        : ObsidianColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: ObsidianTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? ObsidianColors.textInverse.withValues(alpha: 0.85)
                        : ObsidianColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProjectCard(
    BuildContext context,
    HardwareProject proj,
    InventoryProvider inventory,
    int index,
  ) {
    final repComp = _representativeComponent(proj, inventory);
    final partTypes = proj.distinctPartTypesCount;
    final totalUnits = proj.totalAllocatedQuantity;
    final dateStr = proj.targetDate != null
        ? DateFormat('MMM d, y').format(proj.targetDate!)
        : 'No date';

    final Widget thumb;
    if (proj.heroAssetId != null && proj.heroAssetId!.isNotEmpty) {
      thumb = HardwareIllustration.byAssetId(
        assetId: proj.heroAssetId!,
        size: 68,
      );
    } else if (repComp != null) {
      thumb = HardwareIllustration(component: repComp, size: 68);
    } else {
      thumb = Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          color: ObsidianColors.sageTint,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(proj.icon, size: 28, color: ObsidianColors.sage),
      );
    }

    return OrganicSurface(
      variant: index + 1,
      color: ObsidianColors.surfacePrimary,
      borderColor: ObsidianColors.outlineSubtle,
      waveAmplitude: 4.5,
      cornerRadius: 26,
      padding: const EdgeInsets.fromLTRB(12, 14, 8, 14),
      onTap: () => context.push('/project/${proj.id}'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 340;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Left hardware illustration with occasional tiny spark strokes
              Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox(width: 62, height: 62, child: Center(child: thumb)),
                  if (index % 2 == 0)
                    const Positioned(
                      left: -2,
                      top: -2,
                      child: SparkStrokes(size: 16, rotation: -0.7),
                    ),
                ],
              ),
              const SizedBox(width: 8),

              // Main content (ALL status, priority, date, part/unit & progress always visible!)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                proj.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: ObsidianTypography.sans(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: ObsidianColors.textPrimary,
                                  letterSpacing: -0.25,
                                  height: 1.12,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                proj.description,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ObsidianTypography.sans(
                                  fontSize: 11.5,
                                  color: ObsidianColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (!isCompact) _statusPill(proj.status),
                        PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          iconSize: 18,
                          icon: const Icon(
                            Icons.more_vert_rounded,
                            color: ObsidianColors.textMuted,
                            size: 18,
                          ),
                          constraints: const BoxConstraints(minWidth: 168),
                          onSelected: (val) async {
                            switch (val) {
                              case 'open':
                                context.push('/project/${proj.id}');
                                break;
                              case 'edit':
                                context.push('/project/${proj.id}/edit');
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
                                _confirmDeleteProject(context, proj);
                                break;
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'open',
                              child: Text('Open Project'),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Project'),
                            ),
                            const PopupMenuItem(
                              value: 'vault',
                              child: Text('Locate on Vault'),
                            ),
                            if (proj.status != ProjectStatus.archived)
                              const PopupMenuItem(
                                value: 'archive',
                                child: Text('Archive Project'),
                              ),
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
                      ],
                    ),
                    if (isCompact) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _statusPill(proj.status),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 11,
                                color: ObsidianColors.textMuted,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                dateStr,
                                style: ObsidianTypography.sans(
                                  fontSize: 10.5,
                                  color: ObsidianColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.flag_rounded,
                                size: 12,
                                color: proj.priority.color,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                proj.priority.label,
                                style: ObsidianTypography.sans(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: proj.priority.color,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 7),

                    // Parts + Units + Right metadata column
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 2,
                                children: [
                                  _miniMeta(
                                    Icons.memory_rounded,
                                    AppTypography.partTypes(partTypes),
                                  ),
                                  _miniMeta(
                                    Icons.view_in_ar_outlined,
                                    AppTypography.units(totalUnits),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(999),
                                      child: LinearProgressIndicator(
                                        value: proj.completionPercent / 100.0,
                                        minHeight: 6,
                                        backgroundColor:
                                            ObsidianColors.surfaceElevated,
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                          ObsidianColors.sage,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${proj.completionPercent}%',
                                    style: ObsidianTypography.mono(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (!isCompact) ...[
                          const SizedBox(width: 10),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 11,
                                      color: ObsidianColors.textMuted,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      dateStr,
                                      style: ObsidianTypography.sans(
                                        fontSize: 10.5,
                                        color: ObsidianColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.flag_rounded,
                                      size: 12,
                                      color: proj.priority.color,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      proj.priority.label,
                                      style: ObsidianTypography.sans(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: proj.priority.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _statusPill(ProjectStatus status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: status.badgeBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: status == ProjectStatus.inProgress ||
                  status == ProjectStatus.completed
              ? ObsidianColors.sageBorder
              : ObsidianColors.outline,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 11.5, color: status.color),
          const SizedBox(width: 3),
          Text(
            status.label,
            style: ObsidianTypography.sans(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: status.color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniMeta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: ObsidianColors.textMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: ObsidianTypography.sans(
            fontSize: 11.5,
            color: ObsidianColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
