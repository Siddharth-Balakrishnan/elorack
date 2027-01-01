import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/catalogue_picker_sheet.dart';

/// Unified screen for creating a pending Purchase Order OR recording an
/// immediate offline shop purchase ("Purchased offline / Already received").
class CreateOrderScreen extends StatefulWidget {
  final String? initialComponentId;
  final bool initialOffline;

  const CreateOrderScreen({
    super.key,
    this.initialComponentId,
    this.initialOffline = false,
  });

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _vendorCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _trackingCtrl = TextEditingController();
  final _trackingUrlCtrl = TextEditingController();
  final _shippingCtrl = TextEditingController();
  final _discountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _isOfflinePurchase = false;
  DateTime _orderDate = DateTime.now();
  DateTime? _expectedDate;
  bool _isSaving = false;

  final List<_EditableItemRow> _rows = [];

  @override
  void initState() {
    super.initState();
    _isOfflinePurchase = widget.initialOffline;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialComponentId != null) {
        final comp = context
            .read<InventoryProvider>()
            .getComponentById(widget.initialComponentId!);
        if (comp != null) {
          setState(() {
            _rows.add(_EditableItemRow(
              componentId: comp.id,
              name: comp.name,
              sku: comp.sku,
              categoryName: comp.category.name,
              destination: comp.physicalLocation,
              qty: 5,
              unitCost: comp.unitPrice,
              assetId: comp.assetId,
            ));
            if (comp.vendor?.isNotEmpty == true && _vendorCtrl.text.isEmpty) {
              _vendorCtrl.text = comp.vendor!;
            }
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _vendorCtrl.dispose();
    _refCtrl.dispose();
    _trackingCtrl.dispose();
    _trackingUrlCtrl.dispose();
    _shippingCtrl.dispose();
    _discountCtrl.dispose();
    _notesCtrl.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickItem() async {
    final result = await CataloguePickerSheet.show(
      context,
      title: 'Add Component to Order',
    );
    if (result == null || !mounted) return;
    final inventory = context.read<InventoryProvider>();

    if (result.entry != null) {
      final entry = result.entry!;
      final existing = inventory.components.where(
        (c) => c.name.toLowerCase() == entry.name.toLowerCase(),
      );
      final match = existing.isNotEmpty ? existing.first : null;
      setState(() {
        _rows.add(_EditableItemRow(
          componentId: match?.id,
          catalogueId: entry.id,
          name: entry.name,
          sku: match?.sku ?? entry.manufacturerPartNumber,
          subtitle: entry.description,
          categoryName: entry.resolvedCategory.name,
          destination: match?.physicalLocation ?? 'Bin A1 • Shelf 1',
          qty: 1,
          unitCost: match?.unitPrice,
          assetId: entry.hardwareAssetId,
          datasheetUrl: entry.datasheetUrl,
          pinoutUrl: entry.pinoutUrl,
          tags: entry.suggestedTags,
        ));
      });
    } else if (result.customName != null && result.customName!.isNotEmpty) {
      setState(() {
        _rows.add(_EditableItemRow(
          name: result.customName!,
          categoryName: ComponentCategory.misc.name,
          destination: 'Bin A1 • Shelf 1',
          qty: 1,
        ));
      });
    }
  }

  Future<void> _pickDate({required bool isEta}) async {
    final initial = isEta
        ? (_expectedDate ?? DateTime.now().add(const Duration(days: 5)))
        : _orderDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isEta) {
          _expectedDate = picked;
        } else {
          _orderDate = picked;
        }
      });
    }
  }

  Future<void> _submit() async {
    if (_rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one component first.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final procurement = context.read<ProcurementProvider>();
      final inventory = context.read<InventoryProvider>();
      final settings = context.read<SettingsProvider>();

      final drafts = _rows.map((r) {
        return PurchaseOrderItemDraft(
          componentId: r.componentId,
          catalogueId: r.catalogueId,
          name: r.name,
          sku: r.sku,
          subtitle: r.subtitle,
          categoryName: r.categoryName,
          quantity: int.tryParse(r.qtyCtrl.text.trim()) ?? 1,
          unitCost: double.tryParse(r.costCtrl.text.trim()),
          destinationLocation: r.destCtrl.text.trim(),
          assetId: r.assetId,
          datasheetUrl: r.datasheetUrl,
          pinoutUrl: r.pinoutUrl,
          tags: r.tags,
        );
      }).toList();

      if (_isOfflinePurchase) {
        await procurement.recordOfflinePurchase(
          inventory: inventory,
          drafts: drafts,
          vendor: _vendorCtrl.text.trim(),
          purchaseDate: _orderDate,
          currency: settings.currencyCode,
          shippingCost: double.tryParse(_shippingCtrl.text.trim()),
          discount: double.tryParse(_discountCtrl.text.trim()),
          notes: _notesCtrl.text.trim(),
        );
        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Offline purchase recorded & added to Vault stock.'),
            ),
          );
        }
      } else {
        await procurement.placeOrder(
          drafts: drafts,
          vendor: _vendorCtrl.text.trim(),
          externalOrderReference: _refCtrl.text.trim(),
          orderDate: _orderDate,
          expectedDeliveryDate: _expectedDate,
          trackingIdentifier: _trackingCtrl.text.trim(),
          trackingUrl: _trackingUrlCtrl.text.trim(),
          currency: settings.currencyCode,
          shippingCost: double.tryParse(_shippingCtrl.text.trim()),
          discount: double.tryParse(_discountCtrl.text.trim()),
          notes: _notesCtrl.text.trim(),
        );
        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Order placed. Incoming sticky note added to Vault.',
              ),
            ),
          );
        }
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
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: _isOfflinePurchase ? 'Offline Purchase' : 'New Order',
                titleFontSize: 24,
                onBack: () => context.pop(),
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
                    // Offline purchase checkbox toggle
                    StudioCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          value: _isOfflinePurchase,
                          activeColor: ObsidianColors.sagePill,
                          checkColor: ObsidianColors.textInverse,
                          onChanged: (v) =>
                              setState(() => _isOfflinePurchase = v ?? false),
                          title: Text(
                            'Purchased offline / Already received',
                            style: ObsidianTypography.sans(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Immediately increments Vault physical stock with no pending delivery note.',
                            style: ObsidianTypography.sans(
                              fontSize: 11.5,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Items list
                    Row(
                      children: [
                        Text(
                          'Items (${_rows.length})',
                          style: ObsidianTypography.sans(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _pickItem,
                          icon: const Icon(Icons.add_rounded, size: 17),
                          label: const Text('Add Component'),
                        ),
                      ],
                    ),
                    if (_rows.isEmpty)
                      StudioCard(
                        onTap: _pickItem,
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.search_rounded,
                              color: ObsidianColors.sand,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Search catalogue or add a custom part',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: ObsidianTypography.sans(
                                  fontSize: 13.5,
                                  color: ObsidianColors.sand,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      for (var i = 0; i < _rows.length; i++) ...[
                        StudioCard(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _rows[i].name,
                                      style: ObsidianTypography.sans(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      setState(() {
                                        _rows[i].dispose();
                                        _rows.removeAt(i);
                                      });
                                    },
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: ObsidianColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextField(
                                      controller: _rows[i].qtyCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Qty',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: TextField(
                                      controller: _rows[i].costCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      decoration: InputDecoration(
                                        labelText:
                                            'Unit Cost (${settings.currencySymbol})',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _rows[i].destCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Destination Bin / Shelf',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    const SizedBox(height: 12),

                    // Vendor & dates
                    StudioCard(
                      child: Column(
                        children: [
                          TextField(
                            controller: _vendorCtrl,
                            decoration: InputDecoration(
                              labelText: _isOfflinePurchase
                                  ? 'Store / Vendor (Optional)'
                                  : 'Vendor (Optional)',
                              hintText: _isOfflinePurchase
                                  ? 'e.g. Local electronics shop'
                                  : 'e.g. Robu.in, Digi-Key, Mouser',
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (!_isOfflinePurchase) ...[
                            TextField(
                              controller: _refCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Order Reference (Optional)',
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () => _pickDate(isEta: false),
                                  child: InputDecorator(
                                    decoration: InputDecoration(
                                      labelText: _isOfflinePurchase
                                          ? 'Purchase Date'
                                          : 'Order Date',
                                    ),
                                    child: Text(
                                      DateFormat('MMM d, y').format(_orderDate),
                                      style: ObsidianTypography.mono(
                                        fontSize: 12.5,
                                        color: ObsidianColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (!_isOfflinePurchase) ...[
                                const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _pickDate(isEta: true),
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'Expected ETA',
                                      ),
                                      child: Text(
                                        _expectedDate != null
                                            ? DateFormat('MMM d, y')
                                                .format(_expectedDate!)
                                            : 'Optional',
                                        style: ObsidianTypography.mono(
                                          fontSize: 12.5,
                                          color: _expectedDate != null
                                              ? ObsidianColors.textPrimary
                                              : ObsidianColors.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (!_isOfflinePurchase) ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: _trackingCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Tracking ID (Optional)',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _trackingUrlCtrl,
                              keyboardType: TextInputType.url,
                              decoration: const InputDecoration(
                                labelText: 'Tracking URL (Optional)',
                                hintText: 'https://...',
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _shippingCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Shipping (${settings.currencySymbol})',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _discountCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: InputDecoration(
                                    labelText:
                                        'Discount (${settings.currencySymbol})',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _notesCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Notes (Optional)',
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
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: ObsidianColors.surfacePrimary,
          border: Border(top: BorderSide(color: ObsidianColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            child: SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isSaving ? null : _submit,
                icon: Icon(
                  _isOfflinePurchase
                      ? Icons.check_rounded
                      : Icons.local_shipping_outlined,
                ),
                label: Text(
                  _isOfflinePurchase ? 'Record Purchase' : 'Place Order',
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditableItemRow {
  final String? componentId;
  final String? catalogueId;
  final String name;
  final String? sku;
  final String? subtitle;
  final String? categoryName;
  final String? assetId;
  final String? datasheetUrl;
  final String? pinoutUrl;
  final List<String>? tags;

  final TextEditingController qtyCtrl;
  final TextEditingController costCtrl;
  final TextEditingController destCtrl;

  _EditableItemRow({
    this.componentId,
    this.catalogueId,
    required this.name,
    this.sku,
    this.subtitle,
    this.categoryName,
    this.assetId,
    this.datasheetUrl,
    this.pinoutUrl,
    this.tags,
    required int qty,
    double? unitCost,
    String destination = 'Bin A1 • Shelf 1',
  })  : qtyCtrl = TextEditingController(text: '$qty'),
        costCtrl = TextEditingController(
          text: unitCost != null ? unitCost.toStringAsFixed(2) : '',
        ),
        destCtrl = TextEditingController(text: destination);

  void dispose() {
    qtyCtrl.dispose();
    costCtrl.dispose();
    destCtrl.dispose();
  }
}
