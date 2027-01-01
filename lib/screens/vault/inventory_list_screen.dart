import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/stock_indicator.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../features/vault/widgets/vault_filter_sheet.dart';
import '../../models/hardware_component.dart';
import '../../models/workbench_layout.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/workbench_provider.dart';

enum _InventorySort { name, category, available, total, updated, location }

/// Redesigned Obsidian Studio Inventory Catalog (`/vault/inventory`, R03.3.5).
///
/// Mirrors the warm organic workbench character of Vault with unified flat
/// hardware illustrations, subtle wavy card edges, monospace SKU/rack/location
/// metadata, segmented stock bars, and a Flat vs Grouped-by-Rack toggle.
class InventoryListScreen extends StatefulWidget {
  const InventoryListScreen({super.key});

  @override
  State<InventoryListScreen> createState() => _InventoryListScreenState();
}

class _InventoryListScreenState extends State<InventoryListScreen> {
  final _searchCtrl = TextEditingController();
  VaultFilterState _filter = VaultFilterState.empty;
  _InventorySort _sort = _InventorySort.name;
  bool _groupByRack = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openFilters(List<HardwareComponent> all) async {
    final rackIds = all.map((c) => c.effectiveRackId).toSet().toList()..sort();
    final tags = all
        .expand((c) => c.tags.map((t) => t.toLowerCase()))
        .toSet()
        .toList()
      ..sort();
    final next = await VaultFilterSheet.show(
      context,
      initial: _filter,
      availableRackIds: rackIds,
      availableTags: tags,
    );
    if (next != null && mounted) {
      setState(() => _filter = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final procurement = context.watch<ProcurementProvider>();
    final workbench = context.watch<WorkbenchProvider>();
    final racks = workbench.resolveRacksForComponents(inventory.components);
    final rackMap = {for (final r in racks) r.rackId: r};
    final q = _searchCtrl.text.trim().toLowerCase();

    final list = inventory.components.where((c) {
      if (!_filter.matches(c, procurement)) return false;
      if (q.isNotEmpty) {
        final rackLabel = rackMap[c.effectiveRackId]?.name.toLowerCase() ?? '';
        final hit = c.name.toLowerCase().contains(q) ||
            c.sku.toLowerCase().contains(q) ||
            c.category.label.toLowerCase().contains(q) ||
            c.physicalLocation.toLowerCase().contains(q) ||
            rackLabel.contains(q) ||
            c.tags.any((t) => t.toLowerCase().contains(q));
        if (!hit) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      switch (_sort) {
        case _InventorySort.name:
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case _InventorySort.category:
          return a.category.label.compareTo(b.category.label);
        case _InventorySort.available:
          return b.availableQuantity.compareTo(a.availableQuantity);
        case _InventorySort.total:
          return b.totalQuantity.compareTo(a.totalQuantity);
        case _InventorySort.updated:
          return b.updatedAt.compareTo(a.updatedAt);
        case _InventorySort.location:
          return a.physicalLocation.compareTo(b.physicalLocation);
      }
    });

    final totalUnits = list.fold<int>(0, (s, c) => s + c.totalQuantity);
    final lowCount = list.where((c) => c.isLowStock || c.isOutOfStock).length;

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StudioSubHeader(
                title: 'Inventory',
                titleFontSize: 27,
                onBack: () => context.pop(),
                trailing: PopupMenuButton<_InventorySort>(
                  tooltip: 'Sort inventory',
                  icon: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceSecondary,
                      shape: BoxShape.circle,
                      border: Border.all(color: ObsidianColors.outline),
                    ),
                    child: const Icon(
                      Icons.sort_rounded,
                      color: ObsidianColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  onSelected: (v) => setState(() => _sort = v),
                  itemBuilder: (_) => [
                    for (final s in _InventorySort.values)
                      PopupMenuItem(
                        value: s,
                        child: Row(
                          children: [
                            Expanded(child: Text(_sortLabel(s))),
                            if (s == _sort)
                              const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: ObsidianColors.sage,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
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
                    Row(
                      children: [
                        Text(
                          '${list.length} parts · $totalUnits units',
                          style: ObsidianTypography.mono(
                            fontSize: 11.5,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                        if (lowCount > 0) ...[
                          const SizedBox(width: 10),
                          Text(
                            '$lowCount low',
                            style: ObsidianTypography.mono(
                              fontSize: 11.5,
                              color: ObsidianColors.amber,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search name, SKU, rack or bin...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 19),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (q.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                              ),
                            IconButton(
                              tooltip: 'Filter',
                              onPressed: () =>
                                  _openFilters(inventory.components),
                              icon: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Icon(
                                    Icons.filter_list_rounded,
                                    size: 19,
                                    color: _filter.activeCount > 0
                                        ? ObsidianColors.sage
                                        : ObsidianColors.textSecondary,
                                  ),
                                  if (_filter.activeCount > 0)
                                    Positioned(
                                      right: -5,
                                      top: -4,
                                      child: Container(
                                        padding: const EdgeInsets.all(2.5),
                                        decoration: const BoxDecoration(
                                          color: ObsidianColors.sage,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${_filter.activeCount}',
                                          style: ObsidianTypography.mono(
                                            fontSize: 8,
                                            fontWeight: FontWeight.w700,
                                            color: ObsidianColors.textInverse,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _modePill(
                          icon: Icons.format_list_bulleted_rounded,
                          label: 'Flat List',
                          selected: !_groupByRack,
                          onTap: () => setState(() => _groupByRack = false),
                        ),
                        const SizedBox(width: 8),
                        _modePill(
                          icon: Icons.view_in_ar_outlined,
                          label: 'By Rack',
                          selected: _groupByRack,
                          onTap: () => setState(() => _groupByRack = true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          'No matching components.',
                          style: ObsidianTypography.sans(
                            fontSize: 14,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                      )
                    : _groupByRack
                        ? _buildGroupedByRack(list, rackMap, procurement)
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(
                              ObsidianTokens.pagePaddingH,
                              4,
                              ObsidianTokens.pagePaddingH,
                              28 + MediaQuery.paddingOf(context).bottom,
                            ),
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (_, idx) => _componentCard(
                              context,
                              list[idx],
                              rackMap[list[idx].effectiveRackId],
                              procurement,
                              idx,
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGroupedByRack(
    List<HardwareComponent> items,
    Map<String, RackLayout> rackMap,
    ProcurementProvider procurement,
  ) {
    final grouped = <String, List<HardwareComponent>>{};
    for (final c in items) {
      grouped.putIfAbsent(c.effectiveRackId, () => []).add(c);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        final ra = rackMap[a]?.code ?? a;
        final rb = rackMap[b]?.code ?? b;
        return ra.compareTo(rb);
      });

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        ObsidianTokens.pagePaddingH,
        4,
        ObsidianTokens.pagePaddingH,
        28 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: keys.length,
      itemBuilder: (_, gIdx) {
        final rid = keys[gIdx];
        final members = grouped[rid]!;
        final rack = rackMap[rid];
        final hasInferred = members.any((c) => c.rackId == null);

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8, left: 2),
                child: Row(
                  children: [
                    Text(
                      rack != null ? rack.code.toUpperCase() : rid.toUpperCase(),
                      style: ObsidianTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ObsidianColors.sand,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        rack?.name ?? 'Storage',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ObsidianTypography.sans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ObsidianColors.textPrimary,
                        ),
                      ),
                    ),
                    if (hasInferred)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: ObsidianColors.amberTint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'inferred',
                          style: ObsidianTypography.mono(
                            fontSize: 9,
                            color: ObsidianColors.amber,
                          ),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Text(
                      '${members.length}',
                      style: ObsidianTypography.mono(
                        fontSize: 11,
                        color: ObsidianColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < members.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _componentCard(context, members[i], rack, procurement, i + gIdx),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _componentCard(
    BuildContext context,
    HardwareComponent c,
    RackLayout? rack,
    ProcurementProvider procurement,
    int variant,
  ) {
    final incoming = procurement.incomingQuantityForComponent(c.id);
    final loc = AppTypography.formatLocation(c.physicalLocation);
    final rackTag = rack != null ? rack.code : (c.rackId == null ? 'Inferred' : c.rackId!);
    final accent = c.isOutOfStock
        ? ObsidianColors.coral
        : (c.isLowStock ? ObsidianColors.amber : ObsidianColors.sage);

    return OrganicSurface(
      variant: variant,
      cornerRadius: 20,
      waveAmplitude: 2.6,
      color: ObsidianColors.rackSurface,
      borderColor: (c.isOutOfStock || c.isLowStock)
          ? accent.withValues(alpha: 0.36)
          : ObsidianColors.outlineSubtle,
      padding: const EdgeInsets.fromLTRB(12, 11, 6, 11),
      onTap: () => context.push('/component/${c.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          HardwareIllustration(component: c, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.sans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: ObsidianColors.textPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${c.sku} · $rackTag · $loc',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ObsidianTypography.mono(
                    fontSize: 10,
                    color: ObsidianColors.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${c.availableQuantity}',
                      style: ObsidianTypography.mono(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                    Text(
                      ' / ${c.totalQuantity}',
                      style: ObsidianTypography.mono(
                        fontSize: 11.5,
                        color: ObsidianColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    SegmentedStockBar(
                      available: c.availableQuantity,
                      total: c.totalQuantity,
                      segments: 4,
                    ),
                    if (incoming > 0) ...[
                      const SizedBox(width: 8),
                      Text(
                        '+$incoming',
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          color: ObsidianColors.stickyYellow,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Locate on Vault',
            onPressed: () {
              context.read<WorkbenchProvider>().requestFocusComponent(c.id);
              context.pop();
            },
            icon: const Icon(
              Icons.my_location_rounded,
              size: 18,
              color: ObsidianColors.sand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modePill({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? ObsidianColors.sageTint : ObsidianColors.surfaceSecondary,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? ObsidianColors.sageBorder
                  : ObsidianColors.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected
                    ? ObsidianColors.sage
                    : ObsidianColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: ObsidianTypography.sans(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? ObsidianColors.sage
                      : ObsidianColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _sortLabel(_InventorySort s) {
    switch (s) {
      case _InventorySort.name:
        return 'Name (A–Z)';
      case _InventorySort.category:
        return 'Category';
      case _InventorySort.available:
        return 'Available Qty';
      case _InventorySort.total:
        return 'Total Qty';
      case _InventorySort.updated:
        return 'Recently Updated';
      case _InventorySort.location:
        return 'Storage Location';
    }
  }
}
