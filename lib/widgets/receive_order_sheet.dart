import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../models/purchase_order.dart';
import '../providers/inventory_provider.dart';
import '../providers/procurement_provider.dart';

/// Confirmation bottom sheet for partial or full idempotent order receipt.
class ReceiveOrderSheet extends StatefulWidget {
  final PurchaseOrder order;

  const ReceiveOrderSheet({
    super.key,
    required this.order,
  });

  static Future<void> show(
    BuildContext context, {
    required PurchaseOrder order,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReceiveOrderSheet(order: order),
    );
  }

  @override
  State<ReceiveOrderSheet> createState() => _ReceiveOrderSheetState();
}

class _ReceiveOrderSheetState extends State<ReceiveOrderSheet> {
  final String _receiptId = const Uuid().v4();
  final Map<String, TextEditingController> _qtyCtrls = {};
  final Map<String, TextEditingController> _destCtrls = {};
  final _noteCtrl = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    for (final item in widget.order.items) {
      if (item.outstandingQuantity > 0) {
        _qtyCtrls[item.id] =
            TextEditingController(text: '${item.outstandingQuantity}');
        _destCtrls[item.id] = TextEditingController(
          text: item.destinationLocation ?? 'Bin A1 • Shelf 1',
        );
      }
    }
  }

  @override
  void dispose() {
    for (final c in _qtyCtrls.values) {
      c.dispose();
    }
    for (final c in _destCtrls.values) {
      c.dispose();
    }
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final qtyMap = <String, int>{};
      final destMap = <String, String>{};
      for (final entry in _qtyCtrls.entries) {
        final v = int.tryParse(entry.value.text.trim()) ?? 0;
        if (v > 0) {
          qtyMap[entry.key] = v;
          destMap[entry.key] = _destCtrls[entry.key]?.text.trim() ?? '';
        }
      }
      await context.read<ProcurementProvider>().receiveOrderItems(
            orderId: widget.order.id,
            receiptId: _receiptId,
            receivedByItemId: qtyMap,
            destinationByItemId: destMap,
            inventory: context.read<InventoryProvider>(),
            note: _noteCtrl.text.trim(),
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order receipt applied to Vault inventory.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: ObsidianColors.coralTint,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final pendingItems =
        widget.order.items.where((i) => i.outstandingQuantity > 0).toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
      ),
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: ObsidianColors.outline),
          left: BorderSide(color: ObsidianColors.outline),
          right: BorderSide(color: ObsidianColors.outline),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                'Confirm Order Receipt',
                style: ObsidianTypography.sans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Adjust received counts for partial delivery and confirm destination bins.',
                style: ObsidianTypography.sans(
                  fontSize: 12.5,
                  color: ObsidianColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: pendingItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final item = pendingItems[idx];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ObsidianColors.outlineSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.componentNameSnapshot,
                            style: ObsidianTypography.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.outstandingQuantity} outstanding of ${item.orderedQuantity}',
                            style: ObsidianTypography.mono(
                              fontSize: 11,
                              color: ObsidianColors.amber,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: _qtyCtrls[item.id],
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Receiving',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 4,
                                child: TextField(
                                  controller: _destCtrls[item.id],
                                  decoration: const InputDecoration(
                                    labelText: 'Bin / Shelf',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  hintText: 'Optional receipt note',
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _confirm,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Confirm & Add to Vault'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
