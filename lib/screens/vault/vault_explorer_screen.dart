import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_badge.dart';

class VaultExplorerScreen extends StatefulWidget {
  const VaultExplorerScreen({super.key});

  @override
  State<VaultExplorerScreen> createState() => _VaultExplorerScreenState();
}

class _VaultExplorerScreenState extends State<VaultExplorerScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showLowStockAlerts(BuildContext context) {
    final inventory = context.read<InventoryProvider>();
    final lowStock = inventory.lowStockComponents;
    final maxHeight = MediaQuery.of(context).size.height * 0.75;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: AppColors.trackInactive,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(
                      'Low Stock Alerts',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      label: '${lowStock.length}',
                      textColor: lowStock.isEmpty
                          ? AppColors.successDark
                          : AppColors.dangerDark,
                      backgroundColor: lowStock.isEmpty
                          ? AppColors.successBadge
                          : AppColors.dangerBadge,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (lowStock.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 36,
                          color: AppColors.success,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'All components are well-stocked.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: lowStock.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (ctx, index) {
                        final comp = lowStock[index];
                        final loc = AppTypography.formatLocation(comp.physicalLocation);
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Navigator.pop(ctx);
                            context.push('/component/${comp.id}');
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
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
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        comp.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$loc · ${comp.availableQuantity} avail (min ${comp.lowStockThreshold})',
                                        style: AppTypography.mono(fontSize: 11),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge.stock(
                                  availableQuantity: comp.availableQuantity,
                                  lowStockThreshold: comp.lowStockThreshold,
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
        ),
      ),
    );
  }

  void _showRestockDialog(BuildContext context, HardwareComponent comp) {
    final qtyController = TextEditingController(text: '5');
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quick Restock'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              comp.name,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Total: ${comp.totalQuantity} · Available: ${comp.availableQuantity}',
              style: AppTypography.tabular(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Quantity to Add',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g. New shipment received',
              ),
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
              final qty = int.tryParse(qtyController.text.trim()) ?? 0;
              if (qty > 0) {
                await context.read<InventoryProvider>().restockComponent(
                  comp.id,
                  qty,
                  note: noteController.text.trim().isNotEmpty
                      ? noteController.text.trim()
                      : null,
                );
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Restocked ${AppTypography.units(qty)} of ${comp.name}.',
                      ),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text('Restock'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, HardwareComponent comp) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Component'),
        content: Text(
          'Are you sure you want to delete "${comp.name}"? This action cannot be undone.',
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
              try {
                await context.read<InventoryProvider>().deleteComponent(comp.id);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Deleted ${comp.name}.')),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.danger,
                      content: Text(e.toString().replaceAll('Exception: ', '')),
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final settings = context.watch<SettingsProvider>();
    final lowStockCount = inventory.lowStockComponents.length;
    final query = _searchController.text.trim().toLowerCase();

    final visibleComponents = inventory.components.where((c) {
      if (inventory.selectedCategory != null && c.category != inventory.selectedCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchName = c.name.toLowerCase().contains(query);
        final matchSku = c.sku.toLowerCase().contains(query);
        final matchSubtitle = c.subtitle.toLowerCase().contains(query);
        final matchLocation = c.physicalLocation.toLowerCase().contains(query);
        final matchCategory = c.category.label.toLowerCase().contains(query);
        final matchTags = c.tags.any((t) => t.toLowerCase().contains(query));
        if (!matchName &&
            !matchSku &&
            !matchSubtitle &&
            !matchLocation &&
            !matchCategory &&
            !matchTags) {
          return false;
        }
      }
      return true;
    }).toList();

    return GlassBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Clean typographic header (no square logo badge)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Vault',
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'EloRack hardware inventory & bins',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontSize: 13,
                                color: AppColors.textSubtitle,
                              ),
                        ),
                      ],
                    ),
                  ),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        onPressed: () => _showLowStockAlerts(context),
                        tooltip: 'Low stock alerts',
                        icon: const Icon(Icons.notifications_none_rounded, size: 22),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(color: AppColors.border, width: 1),
                          minimumSize: const Size(40, 40),
                        ),
                      ),
                      if (lowStockCount > 0 && settings.lowStockAlerts)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: const BoxDecoration(
                              color: AppColors.danger,
                              borderRadius: BorderRadius.all(Radius.circular(999)),
                            ),
                            constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                            alignment: Alignment.center,
                            child: Text(
                              '$lowStockCount',
                              style: AppTypography.tabular(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => context.go('/settings'),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        settings.userInitials,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Search Bar (live inline filtering)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(fontSize: 13.5),
                decoration: InputDecoration(
                  fillColor: AppColors.surface,
                  hintText: 'Search components, tags, or SKUs...',
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border, width: 1),
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.textTertiary,
                    size: 20,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear_rounded,
                            color: AppColors.textSecondary,
                            size: 19,
                          ),
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : IconButton(
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: AppColors.primary,
                            size: 19,
                          ),
                          tooltip: 'Scan Barcode / QR',
                          onPressed: () => context.go('/scan'),
                        ),
                ),
              ),
            ),

            // Slim horizontal KPI metric strip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: GlassCard(
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMetricCell(
                        label: 'TOTAL ASSETS',
                        value: '${inventory.totalAssetsCount}',
                        valueColor: AppColors.textPrimary,
                      ),
                    ),
                    Container(width: 1, height: 28, color: AppColors.border),
                    Expanded(
                      child: _buildMetricCell(
                        label: 'IN PROJECTS',
                        value: '${inventory.totalActiveInProjectsCount}',
                        valueColor: AppColors.primary,
                      ),
                    ),
                    Container(width: 1, height: 28, color: AppColors.border),
                    Expanded(
                      child: InkWell(
                        onTap: () => _showLowStockAlerts(context),
                        borderRadius: BorderRadius.circular(8),
                        child: _buildMetricCell(
                          label: 'LOW STOCK',
                          value: '$lowStockCount',
                          valueColor: lowStockCount > 0
                              ? AppColors.danger
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Category Filter Pills
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  _buildCategoryChip(
                    label: 'All',
                    isSelected: inventory.selectedCategory == null,
                    onTap: () => inventory.setSelectedCategory(null),
                  ),
                  ...ComponentCategory.values.map(
                    (cat) => _buildCategoryChip(
                      label: cat.label,
                      isSelected: inventory.selectedCategory == cat,
                      onTap: () => inventory.setSelectedCategory(cat),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),

            // Component List
            Expanded(
              child: visibleComponents.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            query.isNotEmpty
                                ? Icons.search_off_rounded
                                : Icons.inventory_2_outlined,
                            size: 40,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            query.isNotEmpty
                                ? 'No matching components'
                                : 'No components found',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () {
                              _searchController.clear();
                              inventory.clearFilters();
                              setState(() {});
                            },
                            child: const Text('Reset filters'),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 100),
                      itemCount: visibleComponents.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, index) {
                        final comp = visibleComponents[index];
                        return _buildComponentCard(context, comp);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCell({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textTertiary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.tabular(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 3, bottom: 3),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  /// Flattened 2-row component card with no nested metric box.
  Widget _buildComponentCard(BuildContext context, HardwareComponent comp) {
    final loc = AppTypography.formatLocation(comp.physicalLocation);

    return GlassCard(
      borderRadius: 14,
      padding: const EdgeInsets.fromLTRB(12, 11, 2, 11),
      onTap: () => context.push('/component/${comp.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Category Icon + Component Name + Status Pill
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: comp.category.badgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        comp.category.icon,
                        color: comp.category.color,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        comp.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge.stock(
                      availableQuantity: comp.availableQuantity,
                      lowStockThreshold: comp.lowStockThreshold,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                // Row 2: Monospace Bin·SKU (full width priority) | Stacked tabular stock summary
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        '$loc·${comp.sku}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          fontSize: 11,
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${comp.availableQuantity}/${comp.totalQuantity}',
                          style: AppTypography.tabular(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: comp.availableQuantity > 0
                                ? AppColors.textPrimary
                                : AppColors.danger,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          comp.inUseQuantity > 0
                              ? '${comp.inUseQuantity} in use'
                              : 'avail',
                          style: AppTypography.tabular(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: comp.inUseQuantity > 0
                                ? AppColors.primary
                                : AppColors.textTertiary,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Overflow menu
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textTertiary,
              size: 18,
            ),
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              minimumSize: const Size(32, 32),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            constraints: const BoxConstraints(minWidth: 180),
            onSelected: (val) {
              switch (val) {
                case 'checkout':
                  context.push('/checkout?componentId=${comp.id}');
                  break;
                case 'restock':
                  _showRestockDialog(context, comp);
                  break;
                case 'edit':
                  context.push('/component/${comp.id}/edit');
                  break;
                case 'delete':
                  _showDeleteDialog(context, comp);
                  break;
              }
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'checkout',
                child: Row(
                  children: [
                    Icon(Icons.output_rounded, size: 17, color: AppColors.primary),
                    SizedBox(width: 10),
                    Text('Checkout to Project'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'restock',
                child: Row(
                  children: [
                    Icon(Icons.add_shopping_cart_rounded, size: 17, color: AppColors.success),
                    SizedBox(width: 10),
                    Text('Quick Restock'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 17, color: AppColors.textPrimary),
                    SizedBox(width: 10),
                    Text('Edit Component'),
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
                    Text('Delete Component', style: TextStyle(color: AppColors.danger)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
