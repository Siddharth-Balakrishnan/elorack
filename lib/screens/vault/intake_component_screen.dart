import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/hardware_component.dart';
import '../../providers/catalogue_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../services/spec_dictionary_service.dart';
import '../../widgets/catalogue_picker_sheet.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/spec_picker_sheet.dart';
import '../../widgets/spec_value_editor.dart';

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
  String? _selectedAssetId;
  bool _saveAsCustomCatalogueEntry = false;
  bool _suppressInlineSuggestions = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _skuController = TextEditingController(text: widget.initialSku ?? '');
    _subtitleController = TextEditingController();
    _locationController = TextEditingController(text: 'Bin A1 · S1');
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

  Future<void> _openCataloguePicker() async {
    final result = await CataloguePickerSheet.show(
      context,
      initialQuery: _nameController.text.trim(),
      title: 'Search Hardware Catalogue',
    );
    if (result == null || !mounted) return;

    if (result.entry != null) {
      final entry = result.entry!;
      final inventory = context.read<InventoryProvider>();
      final existing = inventory.components
          .where((c) => c.name.toLowerCase() == entry.name.toLowerCase())
          .toList();

      if (existing.isNotEmpty) {
        final action = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Already in Vault'),
            content: Text(
              '"${existing.first.name}" already exists at ${existing.first.physicalLocation} (${existing.first.availableQuantity}/${existing.first.totalQuantity} avail). What would you like to do?',
            ),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(ctx, 'restock'),
                child: const Text('Open Existing'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, 'new_bin'),
                child: const Text('Add in Another Bin'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (action == 'restock') {
          context.pushReplacement('/component/${existing.first.id}');
          return;
        }
        if (action == null) return;
      }

      setState(() {
        _nameController.text = entry.name;
        _subtitleController.text = entry.description ?? '';
        _selectedCategory = entry.resolvedCategory;
        _selectedAssetId = entry.hardwareAssetId;
        _saveAsCustomCatalogueEntry = false;
        if (entry.datasheetUrl != null) {
          _datasheetController.text = entry.datasheetUrl!;
        }
        if (entry.pinoutUrl != null) {
          _pinoutController.text = entry.pinoutUrl!;
        }
        if (entry.suggestedTags.isNotEmpty) {
          _tagsController.text = entry.suggestedTags.join(', ');
        }
        for (final pair in _specControllers) {
          pair.key.dispose();
          pair.value.dispose();
        }
        _specControllers.clear();
        for (final sp in entry.specifications.entries) {
          if (sp.value.trim().isNotEmpty) {
            _specControllers.add(
              MapEntry(
                TextEditingController(text: sp.key),
                TextEditingController(text: sp.value),
              ),
            );
          }
        }
        if (entry.package != null && entry.package!.trim().isNotEmpty) {
          _specControllers.add(
            MapEntry(
              TextEditingController(text: 'Package'),
              TextEditingController(text: entry.package!),
            ),
          );
        }
        if (entry.footprint != null && entry.footprint!.trim().isNotEmpty) {
          _specControllers.add(
            MapEntry(
              TextEditingController(text: 'Footprint'),
              TextEditingController(text: entry.footprint!),
            ),
          );
        }
        _generateSku();
      });
    } else if (result.customName != null && result.customName!.isNotEmpty) {
      setState(() {
        _nameController.text = result.customName!;
        _saveAsCustomCatalogueEntry = true;
      });
    }
  }

  void _generateSku() {
    final existingSkus = context
        .read<InventoryProvider>()
        .components
        .map((c) => c.sku.toUpperCase())
        .toSet();
    final prefix = _selectedCategory.name.substring(0, 3).toUpperCase();
    var suffix = 100 + (DateTime.now().millisecondsSinceEpoch % 900);
    var candidate = '$prefix-$suffix';
    while (existingSkus.contains(candidate.toUpperCase())) {
      suffix++;
      candidate = '$prefix-$suffix';
    }
    _skuController.text = candidate;
  }

  Future<void> _showQuantityInputDialog() async {
    final controller = TextEditingController(text: '$_totalQuantity');
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Total Quantity'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: AppTypography.tabular(fontSize: 16, fontWeight: FontWeight.w600),
          decoration: const InputDecoration(
            labelText: 'Physical count in stock',
            hintText: 'e.g. 250',
          ),
          onSubmitted: (val) {
            final parsed = int.tryParse(val.trim());
            if (parsed != null && parsed >= 1) {
              Navigator.pop(ctx, parsed);
            }
          },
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
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null && parsed >= 1) {
                Navigator.pop(ctx, parsed);
              }
            },
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: const Text('Set'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (result != null && mounted) {
      setState(() => _totalQuantity = result);
    }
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
          assetId: _selectedAssetId,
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
        if (_saveAsCustomCatalogueEntry && mounted) {
          await context.read<CatalogueProvider>().addCustomEntry(
                name: newComp.name,
                category: newComp.category.name,
                description: newComp.subtitle,
                tags: newComp.tags,
              );
        }
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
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

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Component' : 'New Component'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: GlassBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              if (!isEdit) ...[
                GlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  onTap: _openCataloguePicker,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.primary,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Search Offline Catalogue',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${context.watch<CatalogueProvider>().totalCount} verified parts · fuzzy match & custom add',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textTertiary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // Essentials Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Essential Information',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nameController,
                      onChanged: (_) => setState(() {
                        _suppressInlineSuggestions = false;
                      }),
                      decoration: const InputDecoration(
                        labelText: 'Component Name *',
                        hintText: 'e.g. ESP32-WROOM-32D',
                      ),
                      validator: (val) =>
                          val == null || val.trim().isEmpty ? 'Required' : null,
                    ),
                    if (!isEdit &&
                        !_suppressInlineSuggestions &&
                        _nameController.text.trim().length >= 2)
                      Builder(builder: (ctx) {
                        final q = _nameController.text.trim();
                        final hits = ctx
                            .watch<CatalogueProvider>()
                            .search(q, limit: 4);
                        final exact = hits.any(
                          (e) => e.name.toLowerCase() == q.toLowerCase(),
                        );
                        if (exact && hits.length == 1) {
                          return const SizedBox.shrink();
                        }
                        return Container(
                          margin: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final entry in hits)
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _nameController.text = entry.name;
                                      _selectedCategory = entry.resolvedCategory;
                                      _selectedAssetId = entry.hardwareAssetId;
                                      _saveAsCustomCatalogueEntry = false;
                                      _suppressInlineSuggestions = true;
                                      if (_subtitleController.text.trim().isEmpty &&
                                          entry.description != null) {
                                        _subtitleController.text =
                                            entry.description!;
                                      }
                                      if (_datasheetController.text.trim().isEmpty &&
                                          entry.datasheetUrl != null) {
                                        _datasheetController.text =
                                            entry.datasheetUrl!;
                                      }
                                      if (_pinoutController.text.trim().isEmpty &&
                                          entry.pinoutUrl != null) {
                                        _pinoutController.text =
                                            entry.pinoutUrl!;
                                      }
                                      if (_tagsController.text.trim().isEmpty &&
                                          entry.suggestedTags.isNotEmpty) {
                                        _tagsController.text =
                                            entry.suggestedTags.join(', ');
                                      }
                                      final existingKeys = _specControllers
                                          .map((p) => p.key.text.trim().toLowerCase())
                                          .toSet();
                                      for (final sp in entry.specifications.entries) {
                                        final canon = SpecDictionaryService
                                            .instance
                                            .canonicalLabel(sp.key);
                                        if (sp.value.trim().isNotEmpty &&
                                            !existingKeys
                                                .contains(canon.toLowerCase())) {
                                          _specControllers.add(MapEntry(
                                            TextEditingController(text: canon),
                                            TextEditingController(text: sp.value),
                                          ));
                                        }
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.memory_rounded,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            entry.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          entry.resolvedCategory.shortLabel,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (!exact)
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _saveAsCustomCatalogueEntry = true;
                                      _suppressInlineSuggestions = true;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.add_circle_outline_rounded,
                                          size: 16,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Add "$q" as custom component',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _skuController,
                            style: AppTypography.mono(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'SKU / Barcode ID *',
                              hintText: 'e.g. MCU-ESP32-32D',
                            ),
                            validator: (val) =>
                                val == null || val.trim().isEmpty ? 'Required' : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _generateSku,
                          tooltip: 'Generate SKU',
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.surfaceMuted,
                            foregroundColor: AppColors.textSecondary,
                            minimumSize: const Size(44, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _subtitleController,
                      decoration: const InputDecoration(
                        labelText: 'Subtitle / Description',
                        hintText: 'Brief summary of component specifications',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ComponentCategory>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Hardware Category',
                      ),
                      items: ComponentCategory.values.map((cat) {
                        return DropdownMenuItem(
                          value: cat,
                          child: Row(
                            children: [
                              Icon(cat.icon, size: 17, color: cat.color),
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

                    // Tappable Quantity Stepper
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Total Quantity',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Tap count to edit',
                                style: TextStyle(fontSize: 11.5, color: AppColors.textSubtitle),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildStepperButton(
                              icon: Icons.remove_rounded,
                              onPressed: _totalQuantity > 1
                                  ? () => setState(() => _totalQuantity--)
                                  : null,
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: 'Tap to enter quantity',
                              child: InkWell(
                                onTap: _showQuantityInputDialog,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  constraints: const BoxConstraints(minWidth: 42),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '$_totalQuantity',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.tabular(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            _buildStepperButton(
                              icon: Icons.add_rounded,
                              onPressed: () => setState(() => _totalQuantity++),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _locationController,
                            style: AppTypography.mono(
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Storage Bin / Shelf *',
                              hintText: 'e.g. Bin A4 · S2',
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
                            style: AppTypography.tabular(fontSize: 13.5),
                            decoration: const InputDecoration(
                              labelText: 'Low Alert At',
                              hintText: '5',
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
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Technical Specs Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Technical Specifications',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final existing = _specControllers
                                .map((e) => e.key.text.trim())
                                .where((k) => k.isNotEmpty)
                                .toSet();
                            final picked = await SpecPickerSheet.show(
                              context,
                              categoryName: _selectedCategory.name,
                              existingKeys: existing,
                            );
                            if (picked != null && mounted) {
                              setState(() {
                                for (final k in picked) {
                                  _specControllers.add(MapEntry(
                                    TextEditingController(text: k),
                                    TextEditingController(),
                                  ));
                                }
                              });
                            }
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Add Spec'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                    if (_specControllers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Add custom key-value specs like voltage, frequency, or interface.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                        ),
                      )
                    else ...[
                      const SizedBox(height: 10),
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
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextFormField(
                                  controller: _specControllers[idx].value,
                                  decoration: InputDecoration(
                                    hintText: 'Value',
                                    suffixIcon: IconButton(
                                      tooltip: 'Typed editor',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.tune_rounded,
                                        size: 16,
                                      ),
                                      onPressed: () async {
                                        final val =
                                            await SpecValueEditorSheet.show(
                                          context,
                                          specKey:
                                              _specControllers[idx].key.text,
                                          initialValue:
                                              _specControllers[idx].value.text,
                                        );
                                        if (val != null && mounted) {
                                          setState(() {
                                            _specControllers[idx].value.text =
                                                val;
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.remove_circle_outline_rounded,
                                  color: AppColors.danger,
                                  size: 20,
                                ),
                                onPressed: () => _removeSpecRow(idx),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Procurement Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Procurement Tracking',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Track vendor & unit purchase cost',
                                style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                              ),
                            ],
                          ),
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
                                hintText: 'e.g. Robu.in, Mouser',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _unitPriceController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: AppTypography.tabular(fontSize: 13.5),
                              decoration: InputDecoration(
                                labelText: 'Unit Price (${context.watch<SettingsProvider>().currencySymbol})',
                                hintText: '0.00',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Documentation Links Card
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Documentation Links',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Link external datasheets and pinouts via URL',
                      style: TextStyle(fontSize: 12, color: AppColors.textSubtitle),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _datasheetController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Datasheet URL (PDF or Web)',
                        hintText: 'https://...',
                        prefixIcon: Icon(Icons.link_rounded, size: 19),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _pinoutController,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Pinout Diagram URL',
                        hintText: 'https://...',
                        prefixIcon: Icon(Icons.link_rounded, size: 19),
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
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveComponent,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Color(0xFFF2ECE1), strokeWidth: 2),
                      )
                    : Text(isEdit ? 'Update Component' : 'Save to EloRack'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepperButton({
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceMuted,
        foregroundColor: AppColors.textPrimary,
        disabledBackgroundColor: AppColors.surfaceMuted.withValues(alpha: 0.5),
        disabledForegroundColor: AppColors.textTertiary,
        minimumSize: const Size(34, 34),
        fixedSize: const Size(34, 34),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
        ),
      ),
    );
  }
}
