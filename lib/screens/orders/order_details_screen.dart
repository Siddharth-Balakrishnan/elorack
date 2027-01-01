import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../models/purchase_order.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/receive_order_sheet.dart';

class OrderDetailsScreen extends StatelessWidget {
  final String orderId;

  const OrderDetailsScreen({
    super.key,
    required this.orderId,
  });

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open $url')),
      );
    }
  }

  void _confirmCancel(BuildContext context, PurchaseOrder order) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text(
          'Cancel the remaining ${order.totalIncomingQuantity} incoming unit(s)? Any already received stock stays safely in Vault.',
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ObsidianColors.coralTint,
              foregroundColor: ObsidianColors.coral,
            ),
            onPressed: () async {
              await context.read<ProcurementProvider>().cancelOrder(order.id);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementProvider>();
    final inventory = context.watch<InventoryProvider>();
    final settings = context.watch<SettingsProvider>();
    final order = procurement.getOrderById(orderId);

    if (order == null) {
      return Scaffold(
        backgroundColor: ObsidianColors.canvas,
        body: StudioBackground(
          child: SafeArea(
            child: Column(
              children: [
                const StudioHeader(showHatch: true, showActions: false),
                StudioSubHeader(
                  title: 'Order Details',
                  onBack: () => context.pop(),
                ),
                const Expanded(
                  child: Center(child: Text('Order not found')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: 'Order Details',
                titleFontSize: 24,
                onBack: () => context.pop(),
                trailing: order.isPending
                    ? IconButton(
                        tooltip: 'Cancel remaining order',
                        onPressed: () => _confirmCancel(context, order),
                        icon: const Icon(
                          Icons.cancel_outlined,
                          color: ObsidianColors.coral,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    4,
                    ObsidianTokens.pagePaddingH,
                    110 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    StudioCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: order.status.badgeBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      order.status.icon,
                                      size: 14,
                                      color: order.status.color,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      order.status.label,
                                      style: ObsidianTypography.sans(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: order.status.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Text(
                                DateFormat('MMM d, y').format(order.orderDate),
                                style: ObsidianTypography.mono(fontSize: 11.5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (order.vendor?.isNotEmpty == true)
                            _infoRow('Vendor', order.vendor!),
                          if (order.externalOrderReference?.isNotEmpty == true)
                            _infoRow('Reference', order.externalOrderReference!),
                          if (order.expectedDeliveryDate != null)
                            _infoRow(
                              'Expected ETA',
                              DateFormat('MMM d, y')
                                  .format(order.expectedDeliveryDate!),
                            ),
                          if (order.actualDeliveryDate != null)
                            _infoRow(
                              'Received On',
                              DateFormat('MMM d, y')
                                  .format(order.actualDeliveryDate!),
                            ),
                          if (order.trackingIdentifier?.isNotEmpty == true)
                            _infoRow('Tracking', order.trackingIdentifier!),
                          if (order.trackingUrl?.isNotEmpty == true)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: OutlinedButton.icon(
                                onPressed: () =>
                                    _openUrl(context, order.trackingUrl!),
                                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                                label: const Text('Open Tracking Link'),
                              ),
                            ),
                          if (order.hasAnyCost) ...[
                            const Divider(height: 20),
                            if (order.shippingCost != null && order.shippingCost! > 0)
                              _infoRow(
                                'Shipping',
                                CurrencyFormatter.format(
                                  order.shippingCost,
                                  symbol: settings.currencySymbol,
                                ),
                              ),
                            if (order.discount != null && order.discount! > 0)
                              _infoRow(
                                'Discount',
                                '-${CurrencyFormatter.format(order.discount, symbol: settings.currencySymbol)}',
                              ),
                            _infoRow(
                              'Total Cost',
                              CurrencyFormatter.format(
                                order.totalCost,
                                symbol: settings.currencySymbol,
                              ),
                              highlight: true,
                            ),
                          ],
                          if (order.notes?.isNotEmpty == true) ...[
                            const Divider(height: 20),
                            Text(
                              order.notes!,
                              style: ObsidianTypography.sans(
                                fontSize: 13,
                                color: ObsidianColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Items (${order.items.length})',
                      style: ObsidianTypography.sans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    StudioCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < order.items.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            Builder(builder: (_) {
                              final item = order.items[i];
                              final comp = item.componentId != null
                                  ? inventory.getComponentById(item.componentId!)
                                  : null;
                              return InkWell(
                                onTap: comp != null
                                    ? () => context.push('/component/${comp.id}')
                                    : null,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 11),
                                  child: Row(
                                    children: [
                                      if (comp != null)
                                        HardwareIllustration(
                                          component: comp,
                                          size: 42,
                                        )
                                      else
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(
                                            color: ObsidianColors.surfaceElevated,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: const Icon(
                                            Icons.memory_rounded,
                                            size: 20,
                                            color: ObsidianColors.textMuted,
                                          ),
                                        ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.componentNameSnapshot,
                                              style: ObsidianTypography.sans(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              'Ordered ${item.orderedQuantity} · Received ${item.receivedQuantity} · Pending ${item.outstandingQuantity}',
                                              style: ObsidianTypography.mono(
                                                fontSize: 11,
                                                color: item.outstandingQuantity > 0
                                                    ? ObsidianColors.amber
                                                    : ObsidianColors.sage,
                                              ),
                                            ),
                                            if (item.destinationLocation != null)
                                              Text(
                                                'Dest: ${item.destinationLocation}',
                                                style: ObsidianTypography.mono(
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (item.unitCost != null)
                                        Text(
                                          CurrencyFormatter.format(
                                            item.lineTotal,
                                            symbol: settings.currencySymbol,
                                          ),
                                          style: ObsidianTypography.mono(
                                            fontSize: 12,
                                            color: ObsidianColors.sand,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                    if (order.isPending) ...[
                      const SizedBox(height: 18),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              ReceiveOrderSheet.show(context, order: order),
                          icon: const Icon(Icons.check_rounded),
                          label: Text(
                            'Receive Items (${order.totalIncomingQuantity} remaining)',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool highlight = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  color: ObsidianColors.textSecondary,
                ),
              ),
            ),
            Text(
              value,
              style: ObsidianTypography.mono(
                fontSize: highlight ? 14 : 12.5,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w500,
                color: highlight
                    ? ObsidianColors.sand
                    : ObsidianColors.textPrimary,
              ),
            ),
          ],
        ),
      );
}
