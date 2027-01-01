import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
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

enum _OrderFilter { all, pending, received, cancelled }

class OrdersScreen extends StatefulWidget {
  final String? filterComponentId;

  const OrdersScreen({
    super.key,
    this.filterComponentId,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _searchCtrl = TextEditingController();
  _OrderFilter _filter = _OrderFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final procurement = context.watch<ProcurementProvider>();
    final inventory = context.watch<InventoryProvider>();
    final settings = context.watch<SettingsProvider>();
    final q = _searchCtrl.text.trim().toLowerCase();

    final orders = procurement.orders.where((o) {
      if (widget.filterComponentId != null &&
          !o.items.any((i) => i.componentId == widget.filterComponentId)) {
        return false;
      }
      switch (_filter) {
        case _OrderFilter.pending:
          if (!o.isPending) return false;
          break;
        case _OrderFilter.received:
          if (o.status != OrderStatus.received) return false;
          break;
        case _OrderFilter.cancelled:
          if (o.status != OrderStatus.cancelled) return false;
          break;
        case _OrderFilter.all:
          break;
      }
      if (q.isNotEmpty) {
        final hitVendor = (o.vendor ?? '').toLowerCase().contains(q);
        final hitRef = (o.externalOrderReference ?? '').toLowerCase().contains(q);
        final hitItem = o.items
            .any((i) => i.componentNameSnapshot.toLowerCase().contains(q));
        if (!hitVendor && !hitRef && !hitItem) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSubHeader(
                title: 'Orders',
                titleFontSize: 28,
                onBack: () => context.pop(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ObsidianTokens.pagePaddingH,
                  0,
                  ObsidianTokens.pagePaddingH,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _metric(
                            Icons.hourglass_top_rounded,
                            '${procurement.pendingOrdersCount}',
                            'pending',
                            ObsidianColors.amber,
                          ),
                          _pipe(),
                          _metric(
                            Icons.local_shipping_outlined,
                            '${procurement.totalIncomingUnits}',
                            'incoming',
                            ObsidianColors.stickyYellow,
                          ),
                          _pipe(),
                          _metric(
                            Icons.check_circle_outline_rounded,
                            '${procurement.receivedOrdersCount}',
                            'received',
                            ObsidianColors.sage,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search vendor, reference or part...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: q.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _filterPill('All', _OrderFilter.all, procurement.orders.length),
                          _filterPill('Pending', _OrderFilter.pending, procurement.pendingOrdersCount),
                          _filterPill('Received', _OrderFilter.received, procurement.receivedOrdersCount),
                          _filterPill('Cancelled', _OrderFilter.cancelled, procurement.cancelledOrders.length),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: orders.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.inventory_outlined,
                                size: 44,
                                color: ObsidianColors.textMuted,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No orders yet',
                                style: ObsidianTypography.sans(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: ObsidianColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Place an incoming order or record an offline shop purchase.',
                                textAlign: TextAlign.center,
                                style: ObsidianTypography.sans(
                                  fontSize: 13,
                                  color: ObsidianColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          ObsidianTokens.pagePaddingH,
                          4,
                          ObsidianTokens.pagePaddingH,
                          110 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) => _orderCard(
                          context,
                          orders[idx],
                          inventory,
                          settings,
                          idx,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/orders/new'),
        backgroundColor: ObsidianColors.sageFill,
        foregroundColor: ObsidianColors.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: ObsidianColors.sageBorder),
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Order'),
      ),
    );
  }

  Widget _orderCard(
    BuildContext context,
    PurchaseOrder order,
    InventoryProvider inventory,
    SettingsProvider settings,
    int index,
  ) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final comp = firstItem?.componentId != null
        ? inventory.getComponentById(firstItem!.componentId!)
        : null;
    final isReceived = order.status == OrderStatus.received;
    final isCancelled = order.status == OrderStatus.cancelled;

    return OrganicSurface(
      variant: index,
      color: ObsidianColors.surfacePrimary,
      borderColor: ObsidianColors.outlineSubtle,
      waveAmplitude: 3.5,
      cornerRadius: 22,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      onTap: () => context.push('/orders/${order.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (comp != null)
            HardwareIllustration(component: comp, size: 54)
          else
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: ObsidianColors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                order.status.icon,
                color: order.status.color,
                size: 24,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.displayTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ObsidianColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (order.vendor?.isNotEmpty == true) order.vendor!,
                    if (order.externalOrderReference?.isNotEmpty == true)
                      '#${order.externalOrderReference}',
                    if (order.isOfflinePurchase) 'Offline Purchase',
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: 11.5,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: order.status.badgeBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        order.status.label,
                        style: ObsidianTypography.sans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: order.status.color,
                        ),
                      ),
                    ),
                    Text(
                      order.isPending
                          ? '${order.totalIncomingQuantity} incoming'
                          : '${order.totalReceivedQuantity}/${order.totalOrderedQuantity} rcvd',
                      style: ObsidianTypography.mono(
                        fontSize: 10.5,
                        color: order.isPending
                            ? ObsidianColors.stickyYellow
                            : ObsidianColors.textMuted,
                      ),
                    ),
                    if (order.expectedDeliveryDate != null && order.isPending)
                      Text(
                        'ETA ${DateFormat('MMM d').format(order.expectedDeliveryDate!)}',
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          color: ObsidianColors.textSecondary,
                        ),
                      ),
                    if (order.hasAnyCost)
                      Text(
                        CurrencyFormatter.format(
                          order.totalCost,
                          symbol: settings.currencySymbol,
                        ),
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: ObsidianColors.sand,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Real "Order received" checkbox (triggers receipt confirmation; never silently removes stock!)
          if (!isCancelled)
            Tooltip(
              message: isReceived
                  ? 'Order received (open details to adjust)'
                  : 'Mark order received',
              child: Checkbox(
                value: isReceived,
                activeColor: ObsidianColors.sagePill,
                checkColor: ObsidianColors.textInverse,
                side: BorderSide(
                  color: order.isPending
                      ? ObsidianColors.amber
                      : ObsidianColors.outline,
                  width: 1.5,
                ),
                onChanged: (checked) {
                  if (isReceived) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Received orders cannot be silently unchecked. Use Audit in Component Details to adjust stock.',
                        ),
                      ),
                    );
                    return;
                  }
                  if (checked == true) {
                    ReceiveOrderSheet.show(context, order: order);
                  }
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _metric(IconData icon, String value, String label, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15.5, color: color),
          const SizedBox(width: 5),
          Text(
            value,
            style: ObsidianTypography.mono(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: ObsidianColors.textPrimary,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: ObsidianTypography.sans(
              fontSize: 12.5,
              color: ObsidianColors.textSecondary,
            ),
          ),
        ],
      );

  Widget _pipe() => Container(
        width: 1,
        height: 14,
        margin: const EdgeInsets.symmetric(horizontal: 10),
        color: ObsidianColors.outlineStrong.withValues(alpha: 0.7),
      );

  Widget _filterPill(String label, _OrderFilter value, int count) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text('$label $count'),
        selected: selected,
        selectedColor: ObsidianColors.sagePill,
        backgroundColor: ObsidianColors.surfacePrimary,
        side: BorderSide(
          color: selected ? ObsidianColors.sagePill : ObsidianColors.outline,
        ),
        labelStyle: ObsidianTypography.sans(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color:
              selected ? ObsidianColors.textInverse : ObsidianColors.textPrimary,
        ),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}
