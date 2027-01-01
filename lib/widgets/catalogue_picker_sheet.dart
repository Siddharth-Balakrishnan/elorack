import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/assets/hardware_illustration.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../models/catalogue_entry.dart';
import '../models/hardware_component.dart';
import '../providers/catalogue_provider.dart';
import '../providers/inventory_provider.dart';

class CataloguePickResult {
  final CatalogueEntry? entry;
  final String? customName;

  const CataloguePickResult.catalogue(this.entry) : customName = null;
  const CataloguePickResult.custom(this.customName) : entry = null;
}

/// Shared Obsidian Studio offline catalogue search modal used identically
/// by both **New Component** and **Order / Offline Purchase** workflows.
class CataloguePickerSheet extends StatefulWidget {
  final String initialQuery;
  final String title;

  const CataloguePickerSheet({
    super.key,
    this.initialQuery = '',
    this.title = 'Select Hardware Component',
  });

  static Future<CataloguePickResult?> show(
    BuildContext context, {
    String initialQuery = '',
    String title = 'Select Hardware Component',
  }) {
    return showModalBottomSheet<CataloguePickResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CataloguePickerSheet(
        initialQuery: initialQuery,
        title: title,
      ),
    );
  }

  @override
  State<CataloguePickerSheet> createState() => _CataloguePickerSheetState();
}

class _CataloguePickerSheetState extends State<CataloguePickerSheet> {
  late final TextEditingController _searchCtrl;
  String? _categoryFilter;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogue = context.watch<CatalogueProvider>();
    final inventory = context.watch<InventoryProvider>();
    final q = _searchCtrl.text.trim();
    final matches = catalogue.search(q, categoryFilter: _categoryFilter, limit: 35);
    final exactExists = q.isNotEmpty &&
        matches.any((e) => e.name.toLowerCase() == q.toLowerCase());
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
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
          padding: EdgeInsets.fromLTRB(18, 12, 18, 10 + bottomInset),
          child: Column(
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
                      widget.title,
                      style: ObsidianTypography.sans(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: ObsidianColors.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ObsidianColors.sageTint,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: ObsidianColors.sageBorder),
                    ),
                    child: Text(
                      '${catalogue.totalCount} parts',
                      style: ObsidianTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.sage,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search Arduino, ESP32, BME280, LM2596...',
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
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _catChip('All', null),
                    for (final c in ComponentCategory.values)
                      _catChip(c.shortLabel, c.name),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              if (q.isNotEmpty && !exactExists) ...[
                Material(
                  color: ObsidianColors.sandTint,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(
                      context,
                      CataloguePickResult.custom(q),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ObsidianColors.sandBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.add_circle_outline_rounded,
                            color: ObsidianColors.sand,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Add "$q"',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ObsidianTypography.sans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ObsidianColors.sand,
                              ),
                            ),
                          ),
                          Text(
                            'Custom',
                            style: ObsidianTypography.mono(
                              fontSize: 11,
                              color: ObsidianColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: matches.isEmpty
                    ? Center(
                        child: Text(
                          q.isEmpty
                              ? 'Catalogue loading...'
                              : 'No catalogue matches for "$q". Use "+ Add" above.',
                          textAlign: TextAlign.center,
                          style: ObsidianTypography.sans(
                            fontSize: 13,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: matches.length,
                        separatorBuilder: (_, _) => const Divider(
                          height: 1,
                          color: ObsidianColors.outlineSubtle,
                        ),
                        itemBuilder: (_, idx) {
                          final entry = matches[idx];
                          final inVault = inventory.components.where(
                            (c) =>
                                c.name.toLowerCase() ==
                                entry.name.toLowerCase(),
                          );
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pop(
                              context,
                              CataloguePickResult.catalogue(entry),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 9,
                                horizontal: 2,
                              ),
                              child: Row(
                                children: [
                                  entry.hardwareAssetId != null
                                      ? HardwareIllustration.byAssetId(
                                          assetId: entry.hardwareAssetId!,
                                          size: 42,
                                        )
                                      : HardwareIllustration(
                                          component: HardwareComponent(
                                            id: entry.id,
                                            name: entry.name,
                                            sku: entry.manufacturerPartNumber ?? '',
                                            subtitle: '',
                                            category: entry.resolvedCategory,
                                            totalQuantity: 0,
                                            physicalLocation: '',
                                            createdAt: DateTime.fromMillisecondsSinceEpoch(0),
                                            updatedAt: DateTime.fromMillisecondsSinceEpoch(0),
                                          ),
                                          size: 40,
                                        ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: ObsidianTypography.sans(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: ObsidianColors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          entry.displaySubtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: ObsidianTypography.sans(
                                            fontSize: 11.5,
                                            color: ObsidianColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (inVault.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: ObsidianColors.sageTint,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'In Vault',
                                        style: ObsidianTypography.mono(
                                          fontSize: 10,
                                          color: ObsidianColors.sage,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: ObsidianColors.textMuted,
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

  Widget _catChip(String label, String? catValue) {
    final selected = _categoryFilter == catValue;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        visualDensity: VisualDensity.compact,
        selectedColor: ObsidianColors.sageTint,
        backgroundColor: ObsidianColors.surfaceSecondary,
        side: BorderSide(
          color: selected ? ObsidianColors.sageBorder : ObsidianColors.outline,
        ),
        labelStyle: ObsidianTypography.mono(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? ObsidianColors.sage : ObsidianColors.textSecondary,
        ),
        onSelected: (_) => setState(() => _categoryFilter = catValue),
      ),
    );
  }
}
