import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/hardware_component.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../providers/workbench_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/status_badge.dart';

class SearchResultsScreen extends StatefulWidget {
  final String initialQuery;

  const SearchResultsScreen({
    super.key,
    this.initialQuery = '',
  });

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  late final TextEditingController _searchController;
  ComponentCategory? _categoryFilter;
  bool _inStockOnly = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final query = _searchController.text.trim().toLowerCase();

    final results = inventory.components.where((c) {
      if (_categoryFilter != null && c.category != _categoryFilter) {
        return false;
      }
      if (_inStockOnly && c.isOutOfStock) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchName = c.name.toLowerCase().contains(query);
        final matchSku = c.sku.toLowerCase().contains(query);
        final matchSub = c.subtitle.toLowerCase().contains(query);
        final matchLoc = c.physicalLocation.toLowerCase().contains(query);
        final matchTag = c.tags.any((t) => t.toLowerCase().contains(query));
        if (!matchName && !matchSku && !matchSub && !matchLoc && !matchTag) {
          return false;
        }
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: GlassBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Search Bar Row
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 16, 8),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: AppColors.textPrimary,
                      onPressed: () => context.pop(),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        autofocus: widget.initialQuery.isEmpty,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(fontSize: 13.5),
                        decoration: InputDecoration(
                          fillColor: AppColors.surface,
                          hintText: 'Search components, SKUs, tags...',
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.border, width: 1),
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.textTertiary,
                            size: 20,
                          ),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchController.text.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  color: AppColors.textSecondary,
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                ),
                              IconButton(
                                icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                                color: AppColors.primary,
                                onPressed: () => context.go('/scan'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Filters Row
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _buildPill(
                      label: 'In Stock Only',
                      isSelected: _inStockOnly,
                      icon: Icons.check_circle_outline_rounded,
                      onTap: () => setState(() => _inStockOnly = !_inStockOnly),
                    ),
                    _buildPill(
                      label: 'All Categories',
                      isSelected: _categoryFilter == null,
                      onTap: () => setState(() => _categoryFilter = null),
                    ),
                    ...ComponentCategory.values.map(
                      (cat) => _buildPill(
                        label: cat.label,
                        isSelected: _categoryFilter == cat,
                        onTap: () => setState(() => _categoryFilter = cat),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Result Count Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: Text(
                  '${results.length} ${results.length == 1 ? 'RESULT' : 'RESULTS'}',
                  style: AppTypography.tabular(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ).copyWith(letterSpacing: 0.6),
                ),
              ),

              // Results List
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.search_off_rounded,
                              size: 40,
                              color: AppColors.textTertiary,
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'No matching hardware found',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Try adjusting your search query or filters',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, index) {
                          final comp = results[index];
                          final loc = AppTypography.formatLocation(comp.physicalLocation);
                          return GlassCard(
                            borderRadius: 14,
                            padding: const EdgeInsets.all(12),
                            onTap: () => context.push('/component/${comp.id}'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    HardwareIllustration(component: comp, size: 36),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        comp.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    StatusBadge.stock(
                                      availableQuantity: comp.availableQuantity,
                                      lowStockThreshold: comp.lowStockThreshold,
                                    ),
                                    IconButton(
                                      tooltip: 'Locate on Vault',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.my_location_rounded,
                                        size: 17,
                                        color: AppColors.primary,
                                      ),
                                      onPressed: () {
                                        context
                                            .read<WorkbenchProvider>()
                                            .requestFocusComponent(comp.id);
                                        context.go('/');
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '$loc · ${comp.sku}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.mono(fontSize: 11),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${comp.availableQuantity} / ${comp.totalQuantity} avail',
                                      style: AppTypography.tabular(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: comp.availableQuantity > 0
                                            ? AppColors.textPrimary
                                            : AppColors.danger,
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPill({
    required String label,
    IconData? icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6, top: 2, bottom: 2),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: isSelected ? const Color(0xFF191512) : AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? const Color(0xFF191512) : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
