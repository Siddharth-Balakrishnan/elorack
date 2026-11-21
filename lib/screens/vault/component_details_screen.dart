import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_badge.dart';

class ComponentDetailsScreen extends StatelessWidget {
  final String componentId;

  const ComponentDetailsScreen({
    super.key,
    required this.componentId,
  });

  Future<void> _launchUrl(BuildContext context, String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not open URL: $urlString'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showRestockDialog(BuildContext context, HardwareComponent comp) {
    final qtyController = TextEditingController(text: '5');
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Restock Component'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Adding inventory for ${comp.name}'),
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Quantity to Add',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g. Supplier replenishment',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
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
                    SnackBar(content: Text('Restocked $qty unit(s).')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Restock'),
          ),
        ],
      ),
    );
  }

  void _showAuditDialog(BuildContext context, HardwareComponent comp) {
    final qtyController = TextEditingController(text: '${comp.totalQuantity}');
    final noteController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log Audit Count'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Counted physical units for ${comp.name}.\n(Currently in use: ${comp.inUseQuantity})',
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: qtyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Actual Total Physical Count',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: InputDecoration(
                labelText: 'Audit Note',
                hintText: 'e.g. Periodic bin count',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newTotal = int.tryParse(qtyController.text.trim());
              if (newTotal != null) {
                try {
                  await context.read<InventoryProvider>().auditComponent(
                    comp.id,
                    newTotal,
                    note: noteController.text.trim().isNotEmpty
                        ? noteController.text.trim()
                        : null,
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Inventory audit logged.')),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.danger,
                        content: Text(e.toString().replaceAll('Exception: ', '')),
                      ),
                    );
                  }
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.catActuator,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Audit'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, HardwareComponent comp) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Component'),
        content: Text('Are you sure you want to delete ${comp.name} from EloRack?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await context.read<InventoryProvider>().deleteComponent(comp.id);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  context.pop();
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
              foregroundColor: Colors.white,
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
    final comp = inventory.getComponentById(componentId);

    if (comp == null) {
      return GlassBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('Component Details')),
          body: const Center(child: Text('Component not found')),
        ),
      );
    }

    final transactions = inventory.getTransactionsForComponent(comp.id);

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Component Details'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => context.pop(),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Component',
              onPressed: () => context.push('/component/${comp.id}/edit'),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              onSelected: (val) {
                switch (val) {
                  case 'restock':
                    _showRestockDialog(context, comp);
                    break;
                  case 'audit':
                    _showAuditDialog(context, comp);
                    break;
                  case 'delete':
                    _showDeleteDialog(context, comp);
                    break;
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'restock',
                  child: Row(
                    children: [
                      Icon(Icons.add_shopping_cart_rounded, size: 18, color: AppColors.success),
                      SizedBox(width: 8),
                      Text('Restock'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'audit',
                  child: Row(
                    children: [
                      Icon(Icons.fact_check_outlined, size: 18, color: AppColors.catActuator),
                      SizedBox(width: 8),
                      Text('Log Audit'),
                    ],
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                      SizedBox(width: 8),
                      Text('Delete Component', style: TextStyle(color: AppColors.danger)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            // Hero Glass Card
            GlassCard(
              borderRadius: 22,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Vector Category Icon Badge (NO PHOTOS)
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: comp.category.badgeBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: comp.category.color.withValues(alpha: 0.3),
                            width: 1.2,
                          ),
                        ),
                        child: Icon(
                          comp.category.icon,
                          color: comp.category.color,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: comp.category.color.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    comp.category.label.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: comp.category.color,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                StatusBadge.stock(
                                  availableQuantity: comp.availableQuantity,
                                  lowStockThreshold: comp.lowStockThreshold,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              comp.name,
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              comp.subtitle,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Location and SKU chips
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.place_rounded, size: 14, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              comp.physicalLocation,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white, width: 1),
                        ),
                        child: Text(
                          'SKU: ${comp.sku}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 3-column Total | In Use | Available summary bar
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatCol('TOTAL', '${comp.totalQuantity}', AppColors.textPrimary),
                        Container(
                          width: 1,
                          height: 30,
                          color: AppColors.textTertiary.withValues(alpha: 0.25),
                        ),
                        _buildStatCol('IN USE', '${comp.inUseQuantity}', AppColors.warningDark),
                        Container(
                          width: 1,
                          height: 30,
                          color: AppColors.textTertiary.withValues(alpha: 0.25),
                        ),
                        _buildStatCol(
                          'AVAILABLE',
                          '${comp.availableQuantity}',
                          comp.availableQuantity > 0 ? AppColors.successDark : AppColors.danger,
                        ),
                      ],
                    ),
                  ),

                  // Procurement pricing if enabled
                  if (comp.isProcurementTracked) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Vendor: ${comp.vendor ?? 'Direct'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        Text(
                          'Unit Price: ${CurrencyFormatter.format(comp.unitPrice)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Inline Action Buttons: Checkout Part & Restock
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: comp.availableQuantity > 0
                        ? () => context.push('/checkout?componentId=${comp.id}')
                        : null,
                    icon: const Icon(Icons.output_rounded, size: 18),
                    label: const Text('Checkout Part'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: () => _showRestockDialog(context, comp),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Restock'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      backgroundColor: Colors.white.withValues(alpha: 0.7),
                      side: BorderSide(color: AppColors.glassBorder, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Technical Specifications Section
            Text(
              'Technical Specifications',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (comp.specs.isEmpty)
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'No technical specifications added yet.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              GlassCard(
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: comp.specs.entries.map((entry) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              entry.key,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              entry.value,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            const SizedBox(height: 20),

            // Documentation & Datasheet (Plain text URLs - NO UPLOADS)
            Text(
              'Documentation',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (comp.datasheetUrl == null && comp.pinoutUrl == null)
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'No external documentation links configured.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else ...[
              if (comp.datasheetUrl != null && comp.datasheetUrl!.isNotEmpty)
                GlassCard.tile(
                  margin: const EdgeInsets.only(bottom: 8),
                  onTap: () => _launchUrl(context, comp.datasheetUrl!),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Datasheet (PDF / Web)',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            Text(
                              'Open manufacturer technical documentation',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.primary),
                    ],
                  ),
                ),
              if (comp.pinoutUrl != null && comp.pinoutUrl!.isNotEmpty)
                GlassCard.tile(
                  margin: const EdgeInsets.only(bottom: 8),
                  onTap: () => _launchUrl(context, comp.pinoutUrl!),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.warningBadge,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_tree_outlined,
                          color: AppColors.warningDark,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pinout & Reference Diagram',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            Text(
                              'View hardware GPIO and wiring pinout',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.warningDark),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 20),

            // Stock History Timeline
            Text(
              'Stock History',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (transactions.isEmpty)
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.all(16),
                child: const Text(
                  'No stock transactions recorded yet.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              GlassCard(
                borderRadius: 18,
                padding: const EdgeInsets.all(14),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: transactions.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 16,
                    color: AppColors.textTertiary.withValues(alpha: 0.15),
                  ),
                  itemBuilder: (ctx, idx) {
                    final tx = transactions[idx];
                    final dateStr = DateFormat('MMM d, y • h:mm a').format(tx.timestamp);
                    final isPositive = tx.quantityDelta > 0;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: tx.type.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(tx.type.icon, color: tx.type.color, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    tx.type.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    isPositive ? '+${tx.quantityDelta}' : '${tx.quantityDelta}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: isPositive ? AppColors.successDark : AppColors.danger,
                                    ),
                                  ),
                                ],
                              ),
                              if (tx.projectName != null)
                                Text(
                                  'Project: ${tx.projectName}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.primary,
                                  ),
                                ),
                              if (tx.note != null && tx.note!.isNotEmpty)
                                Text(
                                  tx.note!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              Text(
                                dateStr,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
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

  Widget _buildStatCol(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
