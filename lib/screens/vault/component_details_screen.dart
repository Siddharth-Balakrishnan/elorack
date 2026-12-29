import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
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
        title: const Text('Restock Component'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Adding inventory for ${comp.name}'),
            const SizedBox(height: 14),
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
                hintText: 'e.g. Supplier replenishment',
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
                    SnackBar(content: Text('Restocked ${AppTypography.units(qty)}.')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
        title: const Text('Log Audit Count'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Counted physical units for ${comp.name}.\nCurrently in use: ${comp.inUseQuantity}',
              style: AppTypography.tabular(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: qtyController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Actual Total Physical Count',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Audit Note',
                hintText: 'e.g. Periodic bin count',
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
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
        title: const Text('Delete Component'),
        content: Text('Are you sure you want to delete ${comp.name} from EloRack?'),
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
    final comp = inventory.getComponentById(componentId);

    if (comp == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Component Details')),
        body: const Center(child: Text('Component not found')),
      );
    }

    final transactions = inventory.getTransactionsForComponent(comp.id);
    final loc = AppTypography.formatLocation(comp.physicalLocation);

    return Scaffold(
      backgroundColor: AppColors.background,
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
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'restock',
                child: Row(
                  children: [
                    Icon(Icons.add_shopping_cart_rounded, size: 17, color: AppColors.success),
                    SizedBox(width: 10),
                    Text('Restock'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'audit',
                child: Row(
                  children: [
                    Icon(Icons.fact_check_outlined, size: 17, color: AppColors.primary),
                    SizedBox(width: 10),
                    Text('Log Audit'),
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
      body: GlassBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
          children: [
            // Summary Card (flattened dividers, no nested stat box)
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
                          color: comp.category.badgeBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          comp.category.icon,
                          color: comp.category.color,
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
                                Text(
                                  comp.category.label.toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: comp.category.color,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const Spacer(),
                                StatusBadge.stock(
                                  availableQuantity: comp.availableQuantity,
                                  lowStockThreshold: comp.lowStockThreshold,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              comp.name,
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            if (comp.subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                comp.subtitle,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Compact monospace bin + SKU line
                  Text(
                    '$loc · ${comp.sku}',
                    style: AppTypography.mono(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  // 3-column Total | In Use | Available strip
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCol('TOTAL', '${comp.totalQuantity}', AppColors.textPrimary),
                      ),
                      Container(width: 1, height: 28, color: AppColors.border),
                      Expanded(
                        child: _buildStatCol('IN USE', '${comp.inUseQuantity}', AppColors.primary),
                      ),
                      Container(width: 1, height: 28, color: AppColors.border),
                      Expanded(
                        child: _buildStatCol(
                          'AVAILABLE',
                          '${comp.availableQuantity}',
                          comp.availableQuantity > 0 ? AppColors.successDark : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  if (comp.isProcurementTracked) ...[
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Vendor: ${comp.vendor?.isNotEmpty == true ? comp.vendor : 'Direct'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        Text(
                          CurrencyFormatter.format(comp.unitPrice),
                          style: AppTypography.tabular(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ).copyWith(
                            fontFamilyFallback: const ['Roboto', 'Noto Sans', 'sans-serif'],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Inline Action Buttons
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: comp.availableQuantity > 0
                        ? () => context.push('/checkout?componentId=${comp.id}')
                        : null,
                    icon: const Icon(Icons.output_rounded, size: 17),
                    label: const Text('Checkout Part'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: () => _showRestockDialog(context, comp),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Restock'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border, width: 1),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Technical Specifications
            Text(
              'Technical Specifications',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (comp.specs.isEmpty)
              const GlassCard(
                borderRadius: 14,
                padding: EdgeInsets.all(14),
                child: Text(
                  'No technical specifications added yet.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    for (int i = 0; i < comp.specs.entries.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 2,
                              child: Text(
                                comp.specs.entries.elementAt(i).key,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(
                                comp.specs.entries.elementAt(i).value,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // Documentation Links
            Text(
              'Documentation',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if ((comp.datasheetUrl == null || comp.datasheetUrl!.isEmpty) &&
                (comp.pinoutUrl == null || comp.pinoutUrl!.isEmpty))
              const GlassCard(
                borderRadius: 14,
                padding: EdgeInsets.all(14),
                child: Text(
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
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          Icons.picture_as_pdf_outlined,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Datasheet (PDF / Web)',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                            ),
                            Text(
                              'Open manufacturer technical documentation',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textSubtitle),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 17, color: AppColors.textTertiary),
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
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          Icons.account_tree_outlined,
                          color: AppColors.warningDark,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pinout & Reference Diagram',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                            ),
                            Text(
                              'View hardware GPIO and wiring pinout',
                              style: TextStyle(fontSize: 11.5, color: AppColors.textSubtitle),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded, size: 17, color: AppColors.textTertiary),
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
              const GlassCard(
                borderRadius: 14,
                padding: EdgeInsets.all(14),
                child: Text(
                  'No stock transactions recorded yet.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              GlassCard(
                borderRadius: 14,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: transactions.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (ctx, idx) {
                    final tx = transactions[idx];
                    final dateStr = DateFormat('MMM d, y · h:mm a').format(tx.timestamp);
                    final isPositive = tx.quantityDelta > 0;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: tx.type.color.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(tx.type.icon, color: tx.type.color, size: 16),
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
                                      style: AppTypography.tabular(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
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
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                const SizedBox(height: 1),
                                Text(
                                  dateStr,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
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
    );
  }

  Widget _buildStatCol(String label, String value, Color color) {
    return Column(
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
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
