import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';

class IntakeComponentScreen extends StatefulWidget {
  final String? editComponentId;
  final String? initialSku;

  const IntakeComponentScreen({
    super.key,
    this.editComponentId,
    this.initialSku,
  });

  @override
  State<IntakeComponentScreen> createState() => _IntakeComponentScreenState();
}

class _IntakeComponentScreenState extends State<IntakeComponentScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _skuController;
  late final TextEditingController _subtitleController;
  late final TextEditingController _locationController;
  late final TextEditingController _lowStockController;
  late final TextEditingController _vendorController;
  late final TextEditingController _unitPriceController;
  late final TextEditingController _datasheetController;
  late final TextEditingController _pinoutController;
  late final TextEditingController _tagsController;

  ComponentCategory _selectedCategory = ComponentCategory.microcontrollers;
  int _totalQuantity = 10;
  bool _isProcurementTracked = false;
  final List<MapEntry<TextEditingController, TextEditingController>> _specControllers = [];

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _skuController = TextEditingController(text: widget.initialSku ?? '');
    _subtitleController = TextEditingController();
    _locationController = TextEditingController(text: 'Bin A1 • Shelf 1');
    _lowStockController = TextEditingController(text: '5');
    _vendorController = TextEditingController();
    _unitPriceController = TextEditingController();
    _datasheetController = TextEditingController();
    _pinoutController = TextEditingController();
    _tagsController = TextEditingController();

    if (widget.editComponentId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadExistingComponent();
      });
    } else if (_skuController.text.isEmpty) {
      _generateSku();
    }
  }

  void _loadExistingComponent() {
    final inventory = context.read<InventoryProvider>();
    final comp = inventory.getComponentById(widget.editComponentId!);
    if (comp != null) {
      setState(() {
        _nameController.text = comp.name;
        _skuController.text = comp.sku;
        _subtitleController.text = comp.subtitle;
        _selectedCategory = comp.category;
        _totalQuantity = comp.totalQuantity;
        _locationController.text = comp.physicalLocation;
        _lowStockController.text = comp.lowStockThreshold.toString();
        _isProcurementTracked = comp.isProcurementTracked;
        _vendorController.text = comp.vendor ?? '';
        _unitPriceController.text = comp.unitPrice?.toStringAsFixed(2) ?? '';
        _datasheetController.text = comp.datasheetUrl ?? '';
        _pinoutController.text = comp.pinoutUrl ?? '';
        _tagsController.text = comp.tags.join(', ');

        _specControllers.clear();
        for (final entry in comp.specs.entries) {
          _specControllers.add(
            MapEntry(
              TextEditingController(text: entry.key),
              TextEditingController(text: entry.value),
            ),
          );
        }
      });
    }
  }

  void _generateSku() {
    final prefix = _selectedCategory.name.substring(0, 3).toUpperCase();
    final randomSuffix = (100 + (DateTime.now().millisecondsSinceEpoch % 900)).toString();
    _skuController.text = '$prefix-$randomSuffix';
  }

  void _addSpecRow([String key = '', String value = '']) {
    setState(() {
      _specControllers.add(
        MapEntry(
          TextEditingController(text: key),
          TextEditingController(text: value),
        ),
      );
    });
  }

  void _removeSpecRow(int index) {
    setState(() {
      _specControllers[index].key.dispose();
      _specControllers[index].value.dispose();
      _specControllers.removeAt(index);
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _subtitleController.dispose();
    _locationController.dispose();
    _lowStockController.dispose();
    _vendorController.dispose();
    _unitPriceController.dispose();
    _datasheetController.dispose();
    _pinoutController.dispose();
    _tagsController.dispose();
    for (final pair in _specControllers) {
      pair.key.dispose();
      pair.value.dispose();
    }
    super.dispose();
  }

  Future<void> _saveComponent() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final inventory = context.read<InventoryProvider>();

      final Map<String, String> specs = {};
      for (final pair in _specControllers) {
        final k = pair.key.text.trim();
        final v = pair.value.text.trim();
        if (k.isNotEmpty && v.isNotEmpty) {
          specs[k] = v;
        }
      }

      final tags = _tagsController.text
          .split(',')
          .map((t) => t.trim().toLowerCase())
          .where((t) => t.isNotEmpty)
          .toList();

      final lowThreshold = int.tryParse(_lowStockController.text.trim()) ?? 5;
      final unitPrice = double.tryParse(_unitPriceController.text.trim());

      if (widget.editComponentId != null) {
        final existing = inventory.getComponentById(widget.editComponentId!);
        if (existing != null) {
          final updated = existing.copyWith(
            name: _nameController.text.trim(),
            sku: _skuController.text.trim(),
            subtitle: _subtitleController.text.trim(),
            category: _selectedCategory,
            totalQuantity: _totalQuantity,
            lowStockThreshold: lowThreshold,
            physicalLocation: _locationController.text.trim(),
            isProcurementTracked: _isProcurementTracked,
            vendor: _isProcurementTracked ? _vendorController.text.trim() : null,
            unitPrice: _isProcurementTracked ? unitPrice : null,
            specs: specs,
            datasheetUrl: _datasheetController.text.trim().isNotEmpty
                ? _datasheetController.text.trim()
                : null,
            pinoutUrl: _pinoutController.text.trim().isNotEmpty
                ? _pinoutController.text.trim()
                : null,
            tags: tags,
          );
          await inventory.updateComponent(updated);
        }
      } else {
        final newComp = HardwareComponent(
          id: const Uuid().v4(),
          name: _nameController.text.trim(),
          sku: _skuController.text.trim(),
          subtitle: _subtitleController.text.trim(),
          category: _selectedCategory,
          totalQuantity: _totalQuantity,
          inUseQuantity: 0,
          lowStockThreshold: lowThreshold,
          physicalLocation: _locationController.text.trim(),
          isProcurementTracked: _isProcurementTracked,
          vendor: _isProcurementTracked ? _vendorController.text.trim() : null,
          unitPrice: _isProcurementTracked ? unitPrice : null,
          specs: specs,
          datasheetUrl: _datasheetController.text.trim().isNotEmpty
              ? _datasheetController.text.trim()
              : null,
          pinoutUrl: _pinoutController.text.trim().isNotEmpty
              ? _pinoutController.text.trim()
              : null,
          tags: tags,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await inventory.addComponent(newComp);
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.textPrimary,
            content: Text(
              widget.editComponentId != null
                  ? 'Updated ${_nameController.text}.'
                  : 'Saved ${_nameController.text} to EloRack.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editComponentId != null;

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(isEdit ? 'Edit Component' : 'New Component'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.pop(),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              // Essentials Glass Card
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ESSENTIAL INFORMATION',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Component Name *',
                        hintText: 'e.g. ESP32-WROOM-32D',
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _skuController,
                            decoration: const InputDecoration(
                              labelText: 'SKU / Barcode ID *',
                              hintText: 'e.g. MCU-ESP32-32D',
                              border: OutlineInputBorder(),
                            ),
                            validator: (val) =>
                                val == null || val.trim().isEmpty ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: _generateSku,
                          tooltip: 'Generate SKU',
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _subtitleController,
                      decoration: const InputDecoration(
                        labelText: 'Subtitle / Description',
                        hintText: 'Brief summary of component specifications',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Category Dropdown
                    DropdownButtonFormField<ComponentCategory>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Hardware Category',
                        border: OutlineInputBorder(),
                      ),
                      items: ComponentCategory.values.map((cat) {
                        return DropdownMenuItem(
                          value: cat,
                          child: Row(
                            children: [
                              Icon(cat.icon, size: 18, color: cat.color),
                              const SizedBox(width: 8),
                              Text(cat.label),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (cat) {
                        if (cat != null) {
                          setState(() {
                            _selectedCategory = cat;
                            if (!isEdit) _generateSku();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),

                    // Quantity Stepper
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Quantity',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            Text(
                              'Physical count in stock',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            IconButton.filledTonal(
                              onPressed: _totalQuantity > 1
                                  ? () => setState(() => _totalQuantity--)
                                  : null,
                              icon: const Icon(Icons.remove),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Text(
                                '$_totalQuantity',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton.filledTonal(
                              onPressed: () => setState(() => _totalQuantity++),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 24),

                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _locationController,
                            decoration: const InputDecoration(
                              labelText: 'Storage Bin / Shelf *',
                              hintText: 'e.g. Bin A4 • Shelf 2',
                              border: OutlineInputBorder(),
                            ),
                            validator: (val) =>
                                val == null || val.trim().isEmpty ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _lowStockController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Low Alert At',
                              hintText: '5',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _tagsController,
                      decoration: const InputDecoration(
                        labelText: 'Tags (comma separated)',
                        hintText: 'e.g. iot, esp32, wifi, 3.3v',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Technical Specs Glass Card
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'TECHNICAL SPECIFICATIONS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                            letterSpacing: 0.6,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _addSpecRow(),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Spec'),
                        ),
                      ],
                    ),
                    if (_specControllers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'No custom key-value specifications added. Tap "+ Add Spec" to add voltage, frequency, interface, etc.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      )
                    else
                      ...List.generate(_specControllers.length, (idx) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: TextFormField(
                                  controller: _specControllers[idx].key,
                                  decoration: const InputDecoration(
                                    hintText: 'Key (e.g. Voltage)',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _specControllers[idx].value,
                                  decoration: const InputDecoration(
                                    hintText: 'Value (e.g. 3.3V)',
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, color: AppColors.danger),
                                onPressed: () => _removeSpecRow(idx),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Procurement Glass Card
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PROCUREMENT TRACKING',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                letterSpacing: 0.6,
                              ),
                            ),
                            Text(
                              'Track vendor & unit purchase costs',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                        Switch(
                          value: _isProcurementTracked,
                          onChanged: (val) => setState(() => _isProcurementTracked = val),
                        ),
                      ],
                    ),
                    if (_isProcurementTracked) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _vendorController,
                              decoration: const InputDecoration(
                                labelText: 'Vendor / Supplier',
                                hintText: 'e.g. Robu.in, Mouser, Digi-Key',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _unitPriceController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Unit Price (₹)',
                                hintText: '0.00',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Documentation Links Glass Card (NO FILE UPLOADS)
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DOCUMENTATION LINKS (NO UPLOADS)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Link external datasheets and pinouts via plain text URL',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _datasheetController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Datasheet URL (PDF or Web)',
                        hintText: 'https://...',
                        prefixIcon: Icon(Icons.link_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _pinoutController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Pinout Diagram URL',
                        hintText: 'https://...',
                        prefixIcon: Icon(Icons.link_rounded),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomSheet: Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.background.withValues(alpha: 0.95),
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveComponent,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        isEdit ? 'Update Component' : 'Save to EloRack',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
