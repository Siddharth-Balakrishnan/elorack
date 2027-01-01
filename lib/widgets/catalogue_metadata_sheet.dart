import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../models/catalogue_entry.dart';
import '../models/hardware_component.dart';

/// Selective diff-review bottom sheet for refreshing or relinking a component's
/// catalogue metadata (R03.3.7) without touching ID, SKU, stock, allocations,
/// rack assignment, or transaction/order history.
class CatalogueMetadataSheet extends StatefulWidget {
  final HardwareComponent component;
  final CatalogueEntry entry;

  const CatalogueMetadataSheet({
    super.key,
    required this.component,
    required this.entry,
  });

  static Future<HardwareComponent?> show(
    BuildContext context, {
    required HardwareComponent component,
    required CatalogueEntry entry,
  }) {
    return showModalBottomSheet<HardwareComponent>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CatalogueMetadataSheet(
        component: component,
        entry: entry,
      ),
    );
  }

  @override
  State<CatalogueMetadataSheet> createState() => _CatalogueMetadataSheetState();
}

class _CatalogueMetadataSheetState extends State<CatalogueMetadataSheet> {
  bool _applyDescription = true;
  bool _applyTags = true;
  bool _applyDatasheet = true;
  bool _applyPinout = true;
  bool _applySpecs = true;
  bool _applyCategory = false;

  @override
  void initState() {
    super.initState();
    _applyCategory = widget.component.category != widget.entry.resolvedCategory;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.component;
    final e = widget.entry;
    final nextDesc = (e.description ?? '').trim();
    final nextDs = (e.datasheetUrl ?? '').trim();
    final nextPin = (e.pinoutUrl ?? '').trim();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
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
              Text(
                'Refresh Catalogue Metadata',
                style: ObsidianTypography.sans(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'From "${e.name}" · Keeps SKU (${c.sku}), stock, rack & history intact',
                style: ObsidianTypography.mono(
                  fontSize: 10.5,
                  color: ObsidianColors.sand,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    _diffRow(
                      label: 'Description',
                      current: c.subtitle.isEmpty ? '(empty)' : c.subtitle,
                      proposed: nextDesc.isEmpty ? '(empty)' : nextDesc,
                      value: _applyDescription,
                      onChanged: (v) => setState(() => _applyDescription = v),
                    ),
                    _diffRow(
                      label: 'Tags',
                      current: c.tags.isEmpty ? '(none)' : c.tags.join(', '),
                      proposed: e.suggestedTags.isEmpty
                          ? '(none)'
                          : e.suggestedTags.join(', '),
                      value: _applyTags,
                      onChanged: (v) => setState(() => _applyTags = v),
                    ),
                    _diffRow(
                      label: 'Datasheet URL',
                      current: c.datasheetUrl?.isNotEmpty == true
                          ? c.datasheetUrl!
                          : '(none)',
                      proposed: nextDs.isNotEmpty ? nextDs : '(clear)',
                      value: _applyDatasheet,
                      onChanged: (v) => setState(() => _applyDatasheet = v),
                    ),
                    if (nextPin.isNotEmpty || (c.pinoutUrl?.isNotEmpty ?? false))
                      _diffRow(
                        label: 'Pinout URL',
                        current: c.pinoutUrl?.isNotEmpty == true
                            ? c.pinoutUrl!
                            : '(none)',
                        proposed: nextPin.isNotEmpty ? nextPin : '(keep)',
                        value: _applyPinout,
                        onChanged: (v) => setState(() => _applyPinout = v),
                      ),
                    _diffRow(
                      label: 'Category',
                      current: c.category.label,
                      proposed: e.resolvedCategory.label,
                      value: _applyCategory,
                      onChanged: (v) => setState(() => _applyCategory = v),
                    ),
                    if (e.specifications.isNotEmpty ||
                        e.package != null ||
                        e.footprint != null)
                      _diffRow(
                        label: 'Package & Specs',
                        current: '${c.specs.length} recorded key(s)',
                        proposed:
                            'Merge package/footprint & ${e.specifications.length} spec(s)',
                        value: _applySpecs,
                        onChanged: (v) => setState(() => _applySpecs = v),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final mergedSpecs = Map<String, String>.from(c.specs);
                        if (_applySpecs) {
                          for (final sp in e.specifications.entries) {
                            if (sp.value.trim().isNotEmpty) {
                              mergedSpecs[sp.key] = sp.value;
                            }
                          }
                          if (e.package != null && e.package!.trim().isNotEmpty) {
                            mergedSpecs['Package'] = e.package!.trim();
                          }
                          if (e.footprint != null &&
                              e.footprint!.trim().isNotEmpty) {
                            mergedSpecs['Footprint'] = e.footprint!.trim();
                          }
                        }

                        final updated = c.copyWith(
                          subtitle: _applyDescription ? nextDesc : c.subtitle,
                          tags: _applyTags ? e.suggestedTags : c.tags,
                          datasheetUrl: _applyDatasheet
                              ? (nextDs.isEmpty ? null : nextDs)
                              : c.datasheetUrl,
                          pinoutUrl: _applyPinout && nextPin.isNotEmpty
                              ? nextPin
                              : c.pinoutUrl,
                          category: _applyCategory
                              ? e.resolvedCategory
                              : c.category,
                          specs: _applySpecs ? mergedSpecs : c.specs,
                        );
                        Navigator.of(context).pop(updated);
                      },
                      child: const Text('Apply Selected'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diffRow({
    required String label,
    required String current,
    required String proposed,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: ObsidianColors.surfaceSecondary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value
              ? ObsidianColors.sageBorder
              : ObsidianColors.outlineSubtle,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          value: value,
          activeColor: ObsidianColors.sagePill,
          checkColor: ObsidianColors.textInverse,
          onChanged: (v) => onChanged(v == true),
          title: Text(
            label,
            style: ObsidianTypography.sans(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 2),
              Text(
                'Now: $current',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ObsidianTypography.mono(
                  fontSize: 10.5,
                  color: ObsidianColors.coral.withValues(alpha: 0.85),
                ),
              ),
              Text(
                'New: $proposed',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ObsidianTypography.mono(
                  fontSize: 10.5,
                  color: ObsidianColors.sage,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
