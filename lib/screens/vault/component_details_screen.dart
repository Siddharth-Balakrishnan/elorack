import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/assets/hardware_asset_resolver.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/organic_surface.dart';
import '../../core/widgets/stock_indicator.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_doodles.dart';
import '../../core/widgets/studio_feedback.dart';
import '../../core/widgets/studio_header.dart';
import '../../core/widgets/studio_selectors.dart';
import '../../features/vault/widgets/annotation_editor_sheet.dart';
import '../../models/hardware_component.dart';
import '../../models/workbench_layout.dart';
import '../../providers/catalogue_provider.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/procurement_provider.dart';
import '../../providers/project_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workbench_provider.dart';
import '../../widgets/catalogue_metadata_sheet.dart';
import '../../widgets/catalogue_picker_sheet.dart';
import '../../widgets/location_editor_sheet.dart';
import '../../widgets/rack_management_sheet.dart';
import '../../widgets/return_part_sheet.dart';
import '../../widgets/spec_picker_sheet.dart';
import '../../widgets/spec_value_editor.dart';

class ComponentDetailsScreen extends StatefulWidget {
  final String componentId;

  const ComponentDetailsScreen({
    super.key,
    required this.componentId,
  });

  @override
  State<ComponentDetailsScreen> createState() => _ComponentDetailsScreenState();
}

class _ComponentDetailsScreenState extends State<ComponentDetailsScreen> {
  int _selectedTab = 0; // 0: Overview, 1: Specs, 2: Usage, 3: History
  String? _hydratedForId;
  int _draftQty = 0;
  int _lastObservedTotalQty = 0;
  bool _qtyDirty = false;
  bool _notesDirty = false;
  bool _tagsDirty = false;
  final _notesController = TextEditingController();
  final _tagInputController = TextEditingController();
  late List<String> _draftTags = [];

  @override
  void dispose() {
    _notesController.dispose();
    _tagInputController.dispose();
    super.dispose();
  }

  void _hydrateDraft(HardwareComponent comp) {
    if (_hydratedForId != comp.id) {
      _hydratedForId = comp.id;
      _draftQty = comp.totalQuantity;
      _lastObservedTotalQty = comp.totalQuantity;
      _qtyDirty = false;
      _notesDirty = false;
      _tagsDirty = false;
      _notesController.text = comp.notes ?? '';
      _draftTags = List<String>.from(comp.tags);
      return;
    }

    // Keep live persisted stock synced immediately unless user intentionally
    // edited the quantity stepper without saving yet.
    if (comp.totalQuantity != _lastObservedTotalQty) {
      _lastObservedTotalQty = comp.totalQuantity;
      if (!_qtyDirty) {
        _draftQty = comp.totalQuantity;
      }
    }
    if (!_notesDirty && _notesController.text != (comp.notes ?? '')) {
      _notesController.text = comp.notes ?? '';
    }
    if (!_tagsDirty && !_listEquals(_draftTags, comp.tags)) {
      _draftTags = List<String>.from(comp.tags);
    }
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _launchUrl(String urlString) async {
    final uri = Uri.tryParse(urlString);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      StudioFeedback.error(context, 'Could not open URL: $urlString');
    }
  }

  Future<void> _saveOverview(HardwareComponent comp) async {
    // Only apply quantity if user explicitly edited the stepper; never let a
    // stale draft overwrite a newer restock/receipt/audit count!
    final effectiveQty = _qtyDirty ? _draftQty : comp.totalQuantity;
    if (effectiveQty < comp.inUseQuantity) {
      StudioFeedback.warning(
        context,
        'Quantity cannot be below ${comp.inUseQuantity} unit(s) currently in use.',
      );
      return;
    }

    try {
      final updated = comp.copyWith(
        totalQuantity: effectiveQty,
        tags: _tagsDirty ? _draftTags : comp.tags,
        notes: _notesDirty
            ? (_notesController.text.trim().isNotEmpty
                ? _notesController.text.trim()
                : null)
            : comp.notes,
      );
      await context.read<InventoryProvider>().updateComponent(updated);
      if (mounted) {
        setState(() {
          _qtyDirty = false;
          _notesDirty = false;
          _tagsDirty = false;
          _lastObservedTotalQty = effectiveQty;
          _draftQty = effectiveQty;
        });
        StudioFeedback.success(context, 'Component updated.');
      }
    } catch (e) {
      if (mounted) {
        StudioFeedback.error(
          context,
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _promptTypeQuantity(HardwareComponent comp) async {
    final ctrl = TextEditingController(text: '$_draftQty');
    final parsed = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Total Quantity'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          style: ObsidianTypography.mono(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: ObsidianColors.textPrimary,
          ),
          decoration: InputDecoration(
            labelText: 'Physical count (min ${comp.inUseQuantity} in use)',
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = int.tryParse(ctrl.text.trim());
              if (v != null && v >= comp.inUseQuantity) {
                Navigator.pop(ctx, v);
              }
            },
            child: const Text('Set'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (parsed != null && mounted) {
      setState(() {
        _draftQty = parsed;
        _qtyDirty = parsed != comp.totalQuantity;
      });
    }
  }

  void _promptAddTag() {
    _tagInputController.clear();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Tag'),
        content: TextField(
          controller: _tagInputController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Wi-Fi, 3.3V'),
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty && !_draftTags.contains(t)) {
              setState(() {
                _draftTags.add(t);
                _tagsDirty = true;
              });
            }
            Navigator.pop(ctx);
          },
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final t = _tagInputController.text.trim();
              if (t.isNotEmpty && !_draftTags.contains(t)) {
                setState(() {
                  _draftTags.add(t);
                  _tagsDirty = true;
                });
              }
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showRestockDialog(HardwareComponent comp) {
    final qtyCtrl = TextEditingController(text: '5');
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restock Component'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Adding inventory for ${comp.name}'),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Quantity to Add'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note (Optional)',
                hintText: 'e.g. Shipment received',
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
              if (qty > 0) {
                await context.read<InventoryProvider>().restockComponent(
                      comp.id,
                      qty,
                      note: noteCtrl.text.trim().isNotEmpty
                          ? noteCtrl.text.trim()
                          : null,
                    );
                setState(() {
                  _draftQty = comp.totalQuantity + qty;
                  _lastObservedTotalQty = comp.totalQuantity + qty;
                  _qtyDirty = false;
                });
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  StudioFeedback.success(
                    context,
                    'Restocked ${AppTypography.units(qty)}.',
                  );
                }
              }
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  void _showAuditDialog(HardwareComponent comp) {
    final qtyCtrl = TextEditingController(text: '${comp.totalQuantity}');
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Physical Audit'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Currently in use: ${comp.inUseQuantity}'),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Actual Total Count'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Audit Note',
                hintText: 'e.g. Bin reconciliation',
              ),
            ),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final v = int.tryParse(qtyCtrl.text.trim());
              if (v == null) return;
              try {
                await context.read<InventoryProvider>().auditComponent(
                      comp.id,
                      v,
                      note: noteCtrl.text.trim().isNotEmpty
                          ? noteCtrl.text.trim()
                          : null,
                    );
                setState(() {
                  _draftQty = v;
                  _lastObservedTotalQty = v;
                  _qtyDirty = false;
                });
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  StudioFeedback.success(context, 'Audit adjustment saved.');
                }
              } catch (e) {
                if (mounted) {
                  StudioFeedback.error(
                    context,
                    e.toString().replaceAll('Exception: ', ''),
                  );
                }
              }
            },
            child: const Text('Save Audit'),
          ),
        ],
      ),
    );
  }

  Future<void> _openCatalogueRefresh(HardwareComponent comp) async {
    final catalogue = context.read<CatalogueProvider>();
    await catalogue.ensureLoaded();
    if (!mounted) return;
    final picked = await CataloguePickerSheet.show(
      context,
      initialQuery: comp.name,
      title: 'Relink Catalogue Entry',
    );
    final entry = picked?.entry;
    if (entry == null || !mounted) return;

    final updated = await CatalogueMetadataSheet.show(
      context,
      component: comp,
      entry: entry,
    );
    if (updated == null || !mounted) return;
    await context.read<InventoryProvider>().updateComponent(updated);
    if (mounted) {
      StudioFeedback.success(
        context,
        'Catalogue metadata refreshed for ${comp.name}.',
      );
    }
  }

  Future<void> _showDeleteDialog(HardwareComponent comp) async {
    final confirmed = await StudioConfirmDialog.show(
      context,
      title: 'Delete Component?',
      message: 'Delete "${comp.name}" from EloRack? This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<InventoryProvider>().deleteComponent(comp.id);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        StudioFeedback.error(
          context,
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final projectProvider = context.watch<ProjectProvider>();
    final procurement = context.watch<ProcurementProvider>();
    final settings = context.watch<SettingsProvider>();
    final workbench = context.watch<WorkbenchProvider>();
    final comp = inventory.getComponentById(widget.componentId);
    final incomingQty =
        comp != null ? procurement.incomingQuantityForComponent(comp.id) : 0;

    if (comp == null) {
      return Scaffold(
        backgroundColor: ObsidianColors.canvas,
        body: StudioBackground(
          child: SafeArea(
            child: Column(
              children: [
                const StudioHeader(showHatch: true, showActions: false),
                StudioSubHeader(
                  title: 'Component Details',
                  onBack: () => context.pop(),
                ),
                const Expanded(
                  child: Center(child: Text('Component not found')),
                ),
              ],
            ),
          ),
        ),
      );
    }

    _hydrateDraft(comp);
    final resolvedAsset = HardwareAssetResolver.resolve(comp);
    final warnings = workbench
        .annotationsForComponent(comp.id)
        .where((a) => a.type == AnnotationType.warningSticker)
        .toList();

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: 'Component Details',
                titleFontSize: 22,
                onBack: () => context.pop(),
                trailing: PopupMenuButton<String>(
                  icon: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: ObsidianColors.surfaceSecondary,
                      shape: BoxShape.circle,
                      border: Border.all(color: ObsidianColors.outline),
                    ),
                    child: const Icon(
                      Icons.more_horiz_rounded,
                      color: ObsidianColors.textPrimary,
                      size: 20,
                    ),
                  ),
                  onSelected: (val) {
                    switch (val) {
                      case 'edit':
                        context.push('/component/${comp.id}/edit');
                        break;
                      case 'refresh_catalogue':
                        _openCatalogueRefresh(comp);
                        break;
                      case 'checkout':
                        context.push('/checkout?componentId=${comp.id}');
                        break;
                      case 'order':
                        context.push('/orders/new?componentId=${comp.id}');
                        break;
                      case 'restock':
                        _showRestockDialog(comp);
                        break;
                      case 'audit':
                        _showAuditDialog(comp);
                        break;
                      case 'vault':
                        context
                            .read<WorkbenchProvider>()
                            .requestFocusComponent(comp.id);
                        context.go('/');
                        break;
                      case 'note':
                        AnnotationEditorSheet.show(
                          context,
                          initialAttachType: AnnotationAttachmentType.component,
                          initialAttachId: comp.id,
                        );
                        break;
                      case 'delete':
                        _showDeleteDialog(comp);
                        break;
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Full Edit Form')),
                    const PopupMenuItem(
                      value: 'refresh_catalogue',
                      child: Text('Refresh Catalogue Metadata'),
                    ),
                    if (comp.availableQuantity > 0)
                      const PopupMenuItem(
                        value: 'checkout',
                        child: Text('Checkout to Project'),
                      ),
                    const PopupMenuItem(value: 'restock', child: Text('Restock')),
                    const PopupMenuItem(
                      value: 'order',
                      child: Text('Order More / Offline Purchase'),
                    ),
                    const PopupMenuItem(value: 'audit', child: Text('Log Audit')),
                    const PopupMenuItem(
                      value: 'vault',
                      child: Text('Locate on Vault'),
                    ),
                    const PopupMenuItem(
                      value: 'note',
                      child: Text('Add Warning / Note'),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Component',
                        style: TextStyle(color: ObsidianColors.coral),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    6,
                    ObsidianTokens.pagePaddingH,
                    32,
                  ),
                  children: [
                    // Hardware Hero Section (responsive on compact screens)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 330;
                        final illustrationBlock = Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: isNarrow ? 210 : 178,
                              height: isNarrow ? 190 : 210,
                              child: OrganicSurface(
                                variant: 3,
                                color: ObsidianColors.heroBlob,
                                waveAmplitude: 12,
                                cornerRadius: 68,
                                padding: const EdgeInsets.all(14),
                                child: Center(
                                  child: HardwareIllustration(
                                    component: comp,
                                    size: isNarrow ? 156 : 152,
                                  ),
                                ),
                              ),
                            ),
                            const Positioned(
                              top: 6,
                              left: 8,
                              child: SparkStrokes(size: 20, rotation: -0.6),
                            ),
                            const Positioned(
                              bottom: 10,
                              right: 8,
                              child: SparkStrokes(size: 20, rotation: 2.2),
                            ),
                          ],
                        );

                        final metaBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.sagePill,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    comp.category.shortLabel,
                                    style: ObsidianTypography.sans(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: ObsidianColors.textInverse,
                                    ),
                                  ),
                                ),
                                if (warnings.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: GestureDetector(
                                      onTap: () => AnnotationEditorSheet.show(
                                        context,
                                        existing: warnings.first,
                                      ),
                                      child: WarningStickerBadge(
                                        text: warnings.first.text,
                                        rotation: -0.11,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              comp.name,
                              style: ObsidianTypography.sans(
                                fontSize: 25,
                                fontWeight: FontWeight.w700,
                                color: ObsidianColors.textPrimary,
                                letterSpacing: -0.6,
                                height: 1.06,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              comp.sku,
                              style: ObsidianTypography.mono(
                                fontSize: 12.5,
                                color: ObsidianColors.textMuted,
                              ),
                            ),
                            if (comp.subtitle.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                comp.subtitle,
                                style: ObsidianTypography.sans(
                                  fontSize: 12.5,
                                  color: ObsidianColors.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            RichText(
                              text: TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${comp.availableQuantity} ',
                                    style: ObsidianTypography.mono(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w700,
                                      color: comp.isOutOfStock
                                          ? ObsidianColors.coral
                                          : ObsidianColors.sage,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'of ${comp.totalQuantity} available',
                                    style: ObsidianTypography.sans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 15,
                                  color: ObsidianColors.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    AppTypography.formatLocation(
                                        comp.physicalLocation),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ObsidianTypography.mono(
                                      fontSize: 12,
                                      color: ObsidianColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            SegmentedStockBar(
                              available: comp.availableQuantity,
                              total: comp.totalQuantity,
                              segments: 8,
                              segmentWidth: 16,
                              segmentHeight: 6,
                              gap: 4,
                              isLowStock: comp.isLowStock,
                              isOutOfStock: comp.isOutOfStock,
                            ),
                            if (incomingQty > 0) ...[
                              const SizedBox(height: 8),
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => context
                                    .push('/orders?componentId=${comp.id}'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ObsidianColors.amberTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: ObsidianColors.amber
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    '$incomingQty incoming on order',
                                    style: ObsidianTypography.mono(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: ObsidianColors.stickyYellow,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        );

                        if (isNarrow) {
                          return Column(
                            children: [
                              illustrationBlock,
                              const SizedBox(height: 16),
                              metaBlock,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            illustrationBlock,
                            const SizedBox(width: 14),
                            Expanded(child: metaBlock),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 22),

                    // Shared 4-tab bar: horizontally scrollable natural pills so labels NEVER truncate
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _tabPill(0, 'Overview', Icons.info_outline_rounded),
                          _tabPill(1, 'Specs', Icons.memory_rounded),
                          _tabPill(2, 'Usage', Icons.hub_outlined),
                          _tabPill(3, 'History', Icons.history_rounded),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Tab Body
                    switch (_selectedTab) {
                      0 => _buildOverviewTab(comp, settings),
                      1 => _buildSpecsTab(comp),
                      2 => _buildUsageTab(comp, projectProvider),
                      _ => _buildHistoryTab(comp, inventory),
                    },

                    // Taped Torn-Paper Illustration Credits card (respects Settings preference!)
                    if (settings.showIllustrationCredits) ...[
                      const SizedBox(height: 24),
                      TapedPaperCard(
                        onTap: () => context.push('/settings/credits'),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: ObsidianColors.surfacePrimary
                                    .withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.image_outlined,
                                size: 19,
                                color: ObsidianColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Illustration credits',
                                    style: ObsidianTypography.sans(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: ObsidianColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${resolvedAsset.source.name} — ${resolvedAsset.source.author}',
                                    style: ObsidianTypography.sans(
                                      fontSize: 12,
                                      color: ObsidianColors.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    '${resolvedAsset.source.licenseId} · ${resolvedAsset.tier.name}',
                                    style: ObsidianTypography.mono(
                                      fontSize: 11,
                                      color: ObsidianColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.open_in_new_rounded,
                              size: 19,
                              color: ObsidianColors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),

                    // Maker Personality Footer
                    SizedBox(
                      height: 76,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: const [
                          Positioned(
                            left: -12,
                            bottom: -14,
                            child: CoffeeRingMark(size: 80, opacity: 0.44),
                          ),
                          MakerEasterEggText(
                            text: '0 magic smoke ♡',
                            rotation: -0.07,
                            fontSize: 20,
                          ),
                          Positioned(
                            right: 2,
                            bottom: -10,
                            child: SmilingChipDoodle(size: 56, rotation: 0.24),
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
    );
  }

  Widget _tabPill(int index, String label, IconData icon) {
    final selected = _selectedTab == index;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: selected ? ObsidianColors.sageTint : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => setState(() => _selectedTab = index),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? ObsidianColors.sageBorder : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected
                      ? ObsidianColors.textPrimary
                      : ObsidianColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  softWrap: false,
                  style: ObsidianTypography.sans(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? ObsidianColors.textPrimary
                        : ObsidianColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewTab(HardwareComponent comp, SettingsProvider settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quantity Row
        _rowContainer(
          icon: Icons.view_in_ar_outlined,
          label: 'Quantity',
          trailing: Container(
            decoration: BoxDecoration(
              color: ObsidianColors.surfaceSecondary,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ObsidianColors.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: _draftQty > comp.inUseQuantity
                      ? () => setState(() {
                            _draftQty--;
                            _qtyDirty = _draftQty != comp.totalQuantity;
                          })
                      : null,
                  icon: const Icon(Icons.remove_rounded, size: 18),
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                ),
                GestureDetector(
                  onTap: () => _promptTypeQuantity(comp),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    child: Text(
                      '$_draftQty',
                      style: ObsidianTypography.mono(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ObsidianColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() {
                    _draftQty++;
                    _qtyDirty = _draftQty != comp.totalQuantity;
                  }),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                ),
              ],
            ),
          ),
        ),
        if (_qtyDirty && _draftQty != comp.totalQuantity) ...[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() {
                _draftQty = comp.totalQuantity;
                _qtyDirty = false;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ObsidianColors.amberTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: ObsidianColors.amber.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Unsaved draft · Live stock is ${comp.totalQuantity} (tap to sync)',
                  style: ObsidianTypography.mono(
                    fontSize: 10,
                    color: ObsidianColors.amber,
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),

        // Storage Rack Row (explicit, separate from Bin/Shelf Location)
        Builder(builder: (ctx) {
          final wb = ctx.watch<WorkbenchProvider>();
          final inv = ctx.watch<InventoryProvider>();
          final allRacks = wb.resolveRacksForComponents(inv.components)
            ..sort((a, b) => a.code.compareTo(b.code));
          final currentRackId = comp.effectiveRackId;
          final currentRack = allRacks
              .where((r) => r.rackId == currentRackId)
              .firstOrNull;
          final rackLabel = currentRack != null
              ? '${currentRack.code} · ${currentRack.name}'
              : (comp.rackId == null ? 'Unassigned' : currentRackId);

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _rowContainer(
              icon: Icons.view_in_ar_outlined,
              label: 'Rack',
              trailing: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final picked = await StudioSelectSheet.show<String>(
                    context,
                    title: 'Move to Storage Rack',
                    subtitle: 'Moves component immediately without changing stock',
                    selectedValue: comp.rackId == null
                        ? '__unassigned__'
                        : currentRackId,
                    options: [
                      ...allRacks.map((r) => StudioOption(
                            value: r.rackId,
                            label: '${r.code} — ${r.name}',
                            icon: Icons.view_in_ar_outlined,
                            color: ObsidianColors.sand,
                          )),
                      const StudioOption(
                        value: '__unassigned__',
                        label: 'Unassigned (auto from bin)',
                        icon: Icons.remove_circle_outline_rounded,
                        color: ObsidianColors.textMuted,
                      ),
                    ],
                    footerActionLabel: 'Create New Rack',
                    onFooterAction: () async {
                      final created =
                          await RackManagementSheet.showCreateOrEditDialog(
                        context,
                      );
                      if (created != null && mounted) {
                        await inv.updateComponent(
                          comp.copyWith(rackId: created.rackId),
                        );
                        if (mounted) {
                          StudioFeedback.success(
                            context,
                            'Moved ${comp.name} to ${created.code}.',
                          );
                        }
                      }
                    },
                  );
                  if (picked == null || !mounted) return;
                  final nextRackId =
                      picked == '__unassigned__' ? null : picked;
                  await inv.updateComponent(comp.copyWith(rackId: nextRackId));
                  if (mounted) {
                    final destLabel = nextRackId == null
                        ? 'Unassigned'
                        : (allRacks
                                .where((r) => r.rackId == nextRackId)
                                .firstOrNull
                                ?.code ??
                            nextRackId);
                    StudioFeedback.success(
                      context,
                      'Moved ${comp.name} to $destLabel.',
                    );
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: ObsidianColors.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 165),
                        child: Text(
                          rackLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.mono(
                            fontSize: 12,
                            color: comp.rackId != null
                                ? ObsidianColors.sand
                                : ObsidianColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.unfold_more_rounded,
                        size: 16,
                        color: ObsidianColors.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),

        // Location Row — opens compact dedicated LocationEditorSheet (R03.3.1)
        _rowContainer(
          icon: Icons.location_on_outlined,
          label: 'Location',
          trailing: InkWell(
            onTap: () async {
              final inv = context.read<InventoryProvider>();
              final wb = context.read<WorkbenchProvider>();
              final rack = wb.getRackById(comp.effectiveRackId);
              final rackLabel = rack != null
                  ? '${rack.code} · ${rack.name}'
                  : (comp.rackId == 'unassigned' ? 'Unassigned' : comp.effectiveRackId);
              final recent = inv.components
                  .map((c) => c.physicalLocation)
                  .toSet()
                  .toList()
                ..sort();
              final updated = await LocationEditorSheet.show(
                context,
                currentLocation: comp.physicalLocation,
                rackLabel: rackLabel,
                recentLocations: recent,
              );
              if (updated != null && mounted && updated != comp.physicalLocation) {
                await inv.updateComponent(
                  comp.copyWith(physicalLocation: updated),
                );
                if (mounted) {
                  StudioFeedback.success(
                    context,
                    'Location updated to $updated.',
                  );
                }
              }
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: ObsidianColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ObsidianColors.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppTypography.formatLocation(comp.physicalLocation),
                    style: ObsidianTypography.mono(
                      fontSize: 12.5,
                      color: ObsidianColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: ObsidianColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Tags Row
        _rowContainer(
          icon: Icons.sell_outlined,
          label: 'Tags',
          expandTrailing: true,
          trailing: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in _draftTags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: ObsidianColors.outline),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        tag,
                        style: ObsidianTypography.sans(
                          fontSize: 12,
                          color: ObsidianColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () => setState(() {
                          _draftTags.remove(tag);
                          _tagsDirty = true;
                        }),
                        child: const Icon(
                          Icons.close_rounded,
                          size: 13,
                          color: ObsidianColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              InkWell(
                onTap: _promptAddTag,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: ObsidianColors.surfaceSecondary,
                    shape: BoxShape.circle,
                    border: Border.all(color: ObsidianColors.outline),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: ObsidianColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Notes Row
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: ObsidianColors.surfacePrimary,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ObsidianColors.outlineSubtle),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(
                  Icons.notes_rounded,
                  size: 19,
                  color: ObsidianColors.textSecondary,
                ),
              ),
              const SizedBox(width: 10),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Notes',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: ObsidianColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _notesController,
                  onChanged: (_) => _notesDirty = true,
                  maxLines: 3,
                  minLines: 2,
                  style: ObsidianTypography.sans(
                    fontSize: 13,
                    color: ObsidianColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Add workbench notes or reminders...',
                    fillColor: ObsidianColors.surfaceSecondary,
                    contentPadding: EdgeInsets.all(10),
                  ),
                ),
              ),
            ],
          ),
        ),

        if (comp.isProcurementTracked) ...[
          const SizedBox(height: 10),
          _rowContainer(
            icon: Icons.receipt_long_outlined,
            label: comp.vendor?.isNotEmpty == true ? comp.vendor! : 'Procurement',
            trailing: Text(
              CurrencyFormatter.format(
                comp.unitPrice,
                symbol: settings.currencySymbol,
              ),
              style: ObsidianTypography.mono(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ObsidianColors.sand,
              ),
            ),
          ),
        ],

        // Incoming procurement card (only when real pending orders exist)
        Builder(builder: (_) {
          final proc = context.watch<ProcurementProvider>();
          final pending = proc.pendingOrdersForComponent(comp.id);
          final incoming = proc.incomingQuantityForComponent(comp.id);
          if (pending.isEmpty || incoming <= 0) return const SizedBox.shrink();
          DateTime? earliestEta;
          for (final o in pending) {
            if (o.expectedDeliveryDate != null &&
                (earliestEta == null ||
                    o.expectedDeliveryDate!.isBefore(earliestEta))) {
              earliestEta = o.expectedDeliveryDate;
            }
          }
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ObsidianColors.amberTint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: ObsidianColors.amber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.local_shipping_outlined,
                    size: 20,
                    color: ObsidianColors.amber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Incoming · $incoming unit${incoming == 1 ? '' : 's'} · ${pending.length} order${pending.length == 1 ? '' : 's'}',
                          style: ObsidianTypography.sans(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: ObsidianColors.amber,
                          ),
                        ),
                        if (earliestEta != null)
                          Text(
                            'Expected ${DateFormat('MMM d').format(earliestEta)}',
                            style: ObsidianTypography.mono(
                              fontSize: 11,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      if (pending.length == 1) {
                        context.push('/orders/${pending.first.id}');
                      } else {
                        context.push('/orders?componentId=${comp.id}');
                      }
                    },
                    child: const Text('View'),
                  ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 16),

        // Primary Save CTA matching reference
        SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: () => _saveOverview(comp),
            icon: const Icon(Icons.check_rounded, size: 22),
            label: const Text('Update component'),
          ),
        ),
        const SizedBox(height: 10),

        // Operational inventory workflows: Checkout, Restock & Order More
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: comp.availableQuantity > 0
                    ? () => context.push('/checkout?componentId=${comp.id}')
                    : null,
                icon: const Icon(Icons.output_rounded, size: 17),
                label: const Text('Checkout Part'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showRestockDialog(comp),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('Restock'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: OutlinedButton.icon(
            onPressed: () => context.push('/orders/new?componentId=${comp.id}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: ObsidianColors.sand,
              side: BorderSide(
                color: ObsidianColors.sand.withValues(alpha: 0.45),
              ),
            ),
            icon: const Icon(Icons.local_shipping_outlined, size: 17),
            label: const Text('Order More'),
          ),
        ),
      ],
    );
  }

  Widget _buildSpecsTab(HardwareComponent comp) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Specifications (${comp.specs.length})',
              style: ObsidianTypography.sans(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ObsidianColors.textSecondary,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () async {
                final picked = await SpecPickerSheet.show(
                  context,
                  categoryName: comp.category.name,
                  existingKeys: comp.specs.keys.toSet(),
                );
                if (picked != null && picked.isNotEmpty && mounted) {
                  final next = Map<String, String>.from(comp.specs);
                  for (final k in picked) {
                    next.putIfAbsent(k, () => '');
                  }
                  await context
                      .read<InventoryProvider>()
                      .updateComponent(comp.copyWith(specs: next));
                }
              },
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('Add Spec'),
            ),
          ],
        ),
        if (comp.specs.isEmpty)
          StudioCard(
            child: Column(
              children: [
                Text(
                  'No technical specifications recorded yet.',
                  style: ObsidianTypography.sans(
                    fontSize: 13.5,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await SpecPickerSheet.show(
                      context,
                      categoryName: comp.category.name,
                    );
                    if (picked != null && picked.isNotEmpty && mounted) {
                      final next = {for (final k in picked) k: ''};
                      await context
                          .read<InventoryProvider>()
                          .updateComponent(comp.copyWith(specs: next));
                    }
                  },
                  icon: const Icon(Icons.tune_rounded, size: 16),
                  label: const Text('Pick Specifications'),
                ),
              ],
            ),
          )
        else
          StudioCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < comp.specs.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () async {
                      final entry = comp.specs.entries.elementAt(i);
                      final updatedVal = await SpecValueEditorSheet.show(
                        context,
                        specKey: entry.key,
                        initialValue: entry.value,
                      );
                      if (updatedVal != null && mounted) {
                        final next = Map<String, String>.from(comp.specs);
                        next[entry.key] = updatedVal;
                        await context
                            .read<InventoryProvider>()
                            .updateComponent(comp.copyWith(specs: next));
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  comp.specs.entries.elementAt(i).key,
                                  style: ObsidianTypography.sans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: ObsidianColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  comp.specs.entries.elementAt(i).value.isEmpty
                                      ? 'Tap to set'
                                      : comp.specs.entries.elementAt(i).value,
                                  style: ObsidianTypography.mono(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: comp.specs.entries
                                            .elementAt(i)
                                            .value
                                            .isEmpty
                                        ? ObsidianColors.sand
                                        : ObsidianColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.edit_outlined,
                            size: 15,
                            color: ObsidianColors.textMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 12),
        if (comp.datasheetUrl?.isNotEmpty == true)
          StudioCard(
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => _launchUrl(comp.datasheetUrl!),
            child: Row(
              children: [
                const Icon(Icons.picture_as_pdf_outlined, color: ObsidianColors.sand),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Manufacturer Datasheet',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.open_in_new_rounded, size: 17, color: ObsidianColors.textMuted),
              ],
            ),
          ),
        if (comp.pinoutUrl?.isNotEmpty == true)
          StudioCard(
            onTap: () => _launchUrl(comp.pinoutUrl!),
            child: Row(
              children: [
                const Icon(Icons.account_tree_outlined, color: ObsidianColors.sage),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Pinout & Reference Diagram',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.open_in_new_rounded, size: 17, color: ObsidianColors.textMuted),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildUsageTab(
    HardwareComponent comp,
    ProjectProvider projectProvider,
  ) {
    final holdings = projectProvider.holdingsForComponent(comp.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'IN USE',
                      style: ObsidianTypography.sans(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.textMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${comp.inUseQuantity}',
                      style: ObsidianTypography.mono(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: ObsidianColors.sand,
                      ),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 32, color: ObsidianColors.outlineSubtle),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'AVAILABLE',
                      style: ObsidianTypography.sans(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: ObsidianColors.textMuted,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${comp.availableQuantity}',
                      style: ObsidianTypography.mono(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: ObsidianColors.sage,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (holdings.isEmpty)
          StudioCard(
            child: Text(
              'Not currently checked out to any project.',
              style: ObsidianTypography.sans(
                fontSize: 13.5,
                color: ObsidianColors.textSecondary,
              ),
            ),
          )
        else
          StudioCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < holdings.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  InkWell(
                    onTap: () => context.push('/project/${holdings[i].project.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: ObsidianColors.sageTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              holdings[i].project.icon,
                              size: 18,
                              color: ObsidianColors.sage,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  holdings[i].project.name,
                                  style: ObsidianTypography.sans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  holdings[i].project.status.label,
                                  style: ObsidianTypography.sans(
                                    fontSize: 11.5,
                                    color: ObsidianColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppTypography.units(holdings[i].quantity),
                            style: ObsidianTypography.mono(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.sage,
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () => ReturnPartSheet.show(
                              context,
                              component: comp,
                              project: holdings[i].project,
                              allocatedQuantity: holdings[i].quantity,
                            ),
                            icon: const Icon(
                              Icons.keyboard_return_rounded,
                              size: 18,
                              color: ObsidianColors.sage,
                            ),
                            tooltip: 'Return units',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildHistoryTab(HardwareComponent comp, InventoryProvider inventory) {
    final txs = inventory.getTransactionsForComponent(comp.id);
    if (txs.isEmpty) {
      return StudioCard(
        child: Text(
          'No stock transactions recorded yet.',
          style: ObsidianTypography.sans(
            fontSize: 13.5,
            color: ObsidianColors.textSecondary,
          ),
        ),
      );
    }

    return StudioCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: txs.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, idx) {
          final tx = txs[idx];
          final pos = tx.quantityDelta > 0;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: tx.type.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(tx.type.icon, size: 16, color: tx.type.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              tx.type.label,
                              style: ObsidianTypography.sans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: ObsidianColors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            pos ? '+${tx.quantityDelta}' : '${tx.quantityDelta}',
                            style: ObsidianTypography.mono(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: pos
                                  ? ObsidianColors.sage
                                  : ObsidianColors.coral,
                            ),
                          ),
                        ],
                      ),
                      if (tx.projectName != null)
                        Text(
                          tx.projectName!,
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            color: ObsidianColors.sand,
                          ),
                        ),
                      if (tx.note != null && tx.note!.isNotEmpty)
                        Text(
                          tx.note!,
                          style: ObsidianTypography.sans(
                            fontSize: 12,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                      Text(
                        DateFormat('MMM d, y · h:mm a').format(tx.timestamp),
                        style: ObsidianTypography.mono(
                          fontSize: 10.5,
                          color: ObsidianColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _rowContainer({
    required IconData icon,
    required String label,
    required Widget trailing,
    bool expandTrailing = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ObsidianColors.outlineSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: ObsidianColors.textSecondary),
          const SizedBox(width: 10),
          if (expandTrailing) ...[
            Text(
              label,
              style: ObsidianTypography.sans(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: ObsidianColors.textPrimary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(child: trailing),
          ] else ...[
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ObsidianTypography.sans(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ObsidianColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            trailing,
          ],
        ],
      ),
    );
  }
}
