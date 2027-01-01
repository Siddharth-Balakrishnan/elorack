import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../core/assets/hardware_illustration.dart';
import '../core/constants/app_typography.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../providers/inventory_provider.dart';

/// Shared Obsidian Studio Low Stock Alerts modal sheet.
class LowStockSheet extends StatelessWidget {
  const LowStockSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const LowStockSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final lowStock = inventory.lowStockComponents;
    final maxHeight = MediaQuery.of(context).size.height * 0.75;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: ObsidianColors.outline, width: 1),
          left: BorderSide(color: ObsidianColors.outline, width: 1),
          right: BorderSide(color: ObsidianColors.outline, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: ObsidianColors.coral,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Low Stock Alerts',
                    style: ObsidianTypography.sans(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: lowStock.isEmpty
                          ? ObsidianColors.sageTint
                          : ObsidianColors.coralTint,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${lowStock.length}',
                      style: ObsidianTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: lowStock.isEmpty
                            ? ObsidianColors.sage
                            : ObsidianColors.coral,
                      ),
                    ),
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
                        size: 40,
                        color: ObsidianColors.sage,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'All components are stocked above their minimums.',
                        textAlign: TextAlign.center,
                        style: ObsidianTypography.sans(
                          fontSize: 13.5,
                          color: ObsidianColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: lowStock.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 1,
                      color: ObsidianColors.outlineSubtle,
                    ),
                    itemBuilder: (ctx, index) {
                      final comp = lowStock[index];
                      final loc =
                          AppTypography.formatLocation(comp.physicalLocation);
                      final isOut = comp.isOutOfStock;
                      final tint = isOut
                          ? ObsidianColors.coral
                          : ObsidianColors.amber;

                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.pop(ctx);
                          context.push('/component/${comp.id}');
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 2,
                          ),
                          child: Row(
                            children: [
                              HardwareIllustration(component: comp, size: 48),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      comp.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ObsidianTypography.sans(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$loc · ${comp.availableQuantity} avail (min ${comp.lowStockThreshold})',
                                      style: ObsidianTypography.mono(
                                        fontSize: 11.5,
                                        color: tint,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Order more',
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  context.push('/orders/new?componentId=${comp.id}');
                                },
                                icon: const Icon(
                                  Icons.local_shipping_outlined,
                                  size: 18,
                                  color: ObsidianColors.amber,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: ObsidianColors.amberTint,
                                  minimumSize: const Size(34, 34),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton(
                                onPressed: () async {
                                  await context
                                      .read<InventoryProvider>()
                                      .restockComponent(
                                        comp.id,
                                        5,
                                        note: 'Quick +5 restock from alerts',
                                      );
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: ObsidianColors.surfaceSecondary,
                                  side: const BorderSide(
                                    color: ObsidianColors.outline,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: Text(
                                  '+5',
                                  style: ObsidianTypography.mono(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: ObsidianColors.sage,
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
      ),
    );
  }
}
