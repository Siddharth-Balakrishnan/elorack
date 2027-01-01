import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';
import '../../../core/theme/obsidian_typography.dart';
import '../../../models/hardware_component.dart';
import '../../../providers/procurement_provider.dart';

/// Immutable multi-criteria filter configuration shared by Vault & Inventory List.
class VaultFilterState {
  final Set<ComponentCategory> categories;
  final Set<String> rackIds;
  final Set<String> tags;
  final bool lowStockOnly;
  final bool availableOnly;
  final bool outOfStockOnly;
  final bool allocatedOnly;
  final bool incomingOnly;

  const VaultFilterState({
    this.categories = const {},
    this.rackIds = const {},
    this.tags = const {},
    this.lowStockOnly = false,
    this.availableOnly = false,
    this.outOfStockOnly = false,
    this.allocatedOnly = false,
    this.incomingOnly = false,
  });

  static const empty = VaultFilterState();

  int get activeCount =>
      categories.length +
      rackIds.length +
      tags.length +
      (lowStockOnly ? 1 : 0) +
      (availableOnly ? 1 : 0) +
      (outOfStockOnly ? 1 : 0) +
      (allocatedOnly ? 1 : 0) +
      (incomingOnly ? 1 : 0);

  bool get isEmpty => activeCount == 0;

  bool matches(HardwareComponent c, ProcurementProvider procurement) {
    if (categories.isNotEmpty && !categories.contains(c.category)) return false;
    if (rackIds.isNotEmpty && !rackIds.contains(c.effectiveRackId)) {
      return false;
    }
    if (tags.isNotEmpty && !c.tags.any((t) => tags.contains(t.toLowerCase()))) {
      return false;
    }
    if (lowStockOnly && !c.isLowStock) return false;
    if (availableOnly && c.availableQuantity <= 0) return false;
    if (outOfStockOnly && !c.isOutOfStock) return false;
    if (allocatedOnly && c.inUseQuantity <= 0) return false;
    if (incomingOnly && procurement.incomingQuantityForComponent(c.id) <= 0) {
      return false;
    }
    return true;
  }

  VaultFilterState copyWith({
    Set<ComponentCategory>? categories,
    Set<String>? rackIds,
    Set<String>? tags,
    bool? lowStockOnly,
    bool? availableOnly,
    bool? outOfStockOnly,
    bool? allocatedOnly,
    bool? incomingOnly,
  }) {
    return VaultFilterState(
      categories: categories ?? this.categories,
      rackIds: rackIds ?? this.rackIds,
      tags: tags ?? this.tags,
      lowStockOnly: lowStockOnly ?? this.lowStockOnly,
      availableOnly: availableOnly ?? this.availableOnly,
      outOfStockOnly: outOfStockOnly ?? this.outOfStockOnly,
      allocatedOnly: allocatedOnly ?? this.allocatedOnly,
      incomingOnly: incomingOnly ?? this.incomingOnly,
    );
  }
}

/// Compact Obsidian Studio filter bottom sheet for Vault & Inventory List.
class VaultFilterSheet extends StatefulWidget {
  final VaultFilterState initial;
  final List<String> availableRackIds;
  final List<String> availableTags;

  const VaultFilterSheet({
    super.key,
    required this.initial,
    required this.availableRackIds,
    required this.availableTags,
  });

  static Future<VaultFilterState?> show(
    BuildContext context, {
    required VaultFilterState initial,
    required List<String> availableRackIds,
    required List<String> availableTags,
  }) {
    return showModalBottomSheet<VaultFilterState>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => VaultFilterSheet(
        initial: initial,
        availableRackIds: availableRackIds,
        availableTags: availableTags,
      ),
    );
  }

  @override
  State<VaultFilterSheet> createState() => _VaultFilterSheetState();
}

class _VaultFilterSheetState extends State<VaultFilterSheet> {
  late Set<ComponentCategory> _categories;
  late Set<String> _rackIds;
  late Set<String> _tags;
  late bool _lowStockOnly;
  late bool _availableOnly;
  late bool _outOfStockOnly;
  late bool _allocatedOnly;
  late bool _incomingOnly;

  @override
  void initState() {
    super.initState();
    _categories = Set.from(widget.initial.categories);
    _rackIds = Set.from(widget.initial.rackIds);
    _tags = Set.from(widget.initial.tags);
    _lowStockOnly = widget.initial.lowStockOnly;
    _availableOnly = widget.initial.availableOnly;
    _outOfStockOnly = widget.initial.outOfStockOnly;
    _allocatedOnly = widget.initial.allocatedOnly;
    _incomingOnly = widget.initial.incomingOnly;
  }

  VaultFilterState get _draft => VaultFilterState(
        categories: _categories,
        rackIds: _rackIds,
        tags: _tags,
        lowStockOnly: _lowStockOnly,
        availableOnly: _availableOnly,
        outOfStockOnly: _outOfStockOnly,
        allocatedOnly: _allocatedOnly,
        incomingOnly: _incomingOnly,
      );

  @override
  Widget build(BuildContext context) {
    final count = _draft.activeCount;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      count > 0 ? 'Filters ($count)' : 'Filters',
                      style: ObsidianTypography.sans(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _categories.clear();
                        _rackIds.clear();
                        _tags.clear();
                        _lowStockOnly = false;
                        _availableOnly = false;
                        _outOfStockOnly = false;
                        _allocatedOnly = false;
                        _incomingOnly = false;
                      });
                    },
                    child: const Text('Clear All'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('Stock & Status'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _toggleChip('Available', _availableOnly,
                              (v) => setState(() => _availableOnly = v)),
                          _toggleChip('Low Stock', _lowStockOnly,
                              (v) => setState(() => _lowStockOnly = v)),
                          _toggleChip('Out of Stock', _outOfStockOnly,
                              (v) => setState(() => _outOfStockOnly = v)),
                          _toggleChip('Allocated', _allocatedOnly,
                              (v) => setState(() => _allocatedOnly = v)),
                          _toggleChip('Incoming Orders', _incomingOnly,
                              (v) => setState(() => _incomingOnly = v)),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _sectionLabel('Category'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final c in ComponentCategory.values)
                            _toggleChip(
                              c.label,
                              _categories.contains(c),
                              (v) => setState(() {
                                if (v) {
                                  _categories.add(c);
                                } else {
                                  _categories.remove(c);
                                }
                              }),
                            ),
                        ],
                      ),
                      if (widget.availableRackIds.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionLabel('Rack'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final rid in widget.availableRackIds)
                              _toggleChip(
                                rid.replaceFirst('rack-', 'Rack ').toUpperCase(),
                                _rackIds.contains(rid),
                                (v) => setState(() {
                                  if (v) {
                                    _rackIds.add(rid);
                                  } else {
                                    _rackIds.remove(rid);
                                  }
                                }),
                              ),
                          ],
                        ),
                      ],
                      if (widget.availableTags.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _sectionLabel('Tags'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final tag in widget.availableTags.take(24))
                              _toggleChip(
                                '#$tag',
                                _tags.contains(tag),
                                (v) => setState(() {
                                  if (v) {
                                    _tags.add(tag);
                                  } else {
                                    _tags.remove(tag);
                                  }
                                }),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, _draft),
                  child: Text(
                    count > 0 ? 'Apply $count Filter${count == 1 ? '' : 's'}' : 'Apply Filters',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: ObsidianTypography.sans(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: ObsidianColors.textSecondary,
          ),
        ),
      );

  Widget _toggleChip(String label, bool selected, ValueChanged<bool> onChanged) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onChanged,
      selectedColor: ObsidianColors.sageTint,
      backgroundColor: ObsidianColors.surfaceSecondary,
      checkmarkColor: ObsidianColors.sage,
      side: BorderSide(
        color: selected ? ObsidianColors.sageBorder : ObsidianColors.outline,
      ),
      labelStyle: ObsidianTypography.sans(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? ObsidianColors.sage : ObsidianColors.textPrimary,
      ),
    );
  }
}
