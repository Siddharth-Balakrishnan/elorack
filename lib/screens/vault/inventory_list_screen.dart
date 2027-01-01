import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../features/vault/widgets/vault_filter_sheet.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/workbench_provider.dart';

enum _InventorySort { name, category, available, total, updated, location }

/// Dedicated lazy-rendered Inventory List page (`/vault/inventory`).
class InventoryListScreen extends StatefulWidget {
  const InventoryListScreen({super.key});

  @override
  State<InventoryListScreen> createState() => _InventoryListScreenState();
}

class _InventoryListScreenState extends State<InventoryListScreen> {
  final _searchCtrl = TextEditingController();
  VaultFilterState _filter = VaultFilterState.empty;
  _InventorySort _sort = _InventorySort.name;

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
    final q = _searchCtrl.text.trim().toLowerCase();

    final list = inventory.components.where((c) {
      if (!_filter.matches(c, procurement)) return false;
      if (q.isNotEmpty) {
        final hit = c.name.toLowerCase().contains(q) ||
            c.sku.toLowerCase().contains(q) ||
            c.category.label.toLowerCase().contains(q) ||
            c.physicalLocation.toLowerCase().contains(q) ||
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
                titleFontSize: 28,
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
                    Text(
                      '${list.length} components · $totalUnits units',
                      style: ObsidianTypography.mono(
                        fontSize: 12,
                        color: ObsidianColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              hintText: 'Search inventory...',
                              prefixIcon: const Icon(Icons.search_rounded, size: 20),
                              suffixIcon: IconButton(
                                tooltip: 'Filter',
                                onPressed: () =>
                                    _openFilters(inventory.components),
                                icon: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Icon(
                                      Icons.filter_list_rounded,
                                      size: 20,
                                      color: _filter.activeCount > 0
                                          ? ObsidianColors.sage
                                          : ObsidianColors.textSecondary,
                                    ),
                                    if (_filter.activeCount > 0)
                                      Positioned(
                                        right: -5,
                                        top: -4,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: ObsidianColors.sage,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Text(
                                            '${_filter.activeCount}',
                                            style: ObsidianTypography.mono(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w700,
                                              color: ObsidianColors.textInverse,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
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
                    : ListView.separated(
                        padding: EdgeInsets.fromLTRB(
                          ObsidianTokens.pagePaddingH,
                          4,
                          ObsidianTokens.pagePaddingH,
                          24 + MediaQuery.paddingOf(context).bottom,
                        ),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, idx) {
                          final c = list[idx];
                          final incoming =
                              procurement.incomingQuantityForComponent(c.id);
                          final loc =
                              AppTypography.formatLocation(c.physicalLocation);
                          final warn = c.isOutOfStock || c.isLowStock;

                          return Material(
                            color: ObsidianColors.surfacePrimary,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => context.push('/component/${c.id}'),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: ObsidianColors.outlineSubtle,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    HardwareIllustration(component: c, size: 52),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            c.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ObsidianTypography.sans(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${c.sku} · ${c.category.shortLabel} · $loc',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: ObsidianTypography.mono(
                                              fontSize: 10.5,
                                              color: ObsidianColors.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                '${c.availableQuantity} / ${c.totalQuantity} avail',
                                                style: ObsidianTypography.mono(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: warn
                                                      ? (c.isOutOfStock
                                                          ? ObsidianColors.coral
                                                          : ObsidianColors.amber)
                                                      : ObsidianColors.sage,
                                                ),
                                              ),
                                              if (incoming > 0)
                                                Text(
                                                  '+$incoming incoming',
                                                  style: ObsidianTypography.mono(
                                                    fontSize: 10.5,
                                                    color: ObsidianColors
                                                        .stickyYellow,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Locate on Vault',
                                      onPressed: () {
                                        context
                                            .read<WorkbenchProvider>()
                                            .requestFocusComponent(c.id);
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
