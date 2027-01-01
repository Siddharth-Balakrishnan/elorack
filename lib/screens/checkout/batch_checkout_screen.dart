import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/assets/hardware_illustration.dart';
import '../../core/constants/app_typography.dart';
import '../../core/theme/obsidian_colors.dart';
import '../../core/theme/obsidian_tokens.dart';
import '../../core/theme/obsidian_typography.dart';
import '../../core/widgets/studio_background.dart';
import '../../core/widgets/studio_header.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';

/// Multi-component batch checkout workflow with expandable cards, duplicate
/// merging, final confirmation sheet, and atomic validation (R03 §11.3–11.8).
class BatchCheckoutScreen extends StatefulWidget {
  final String projectId;

  const BatchCheckoutScreen({
    super.key,
    required this.projectId,
  });

  @override
  State<BatchCheckoutScreen> createState() => _BatchCheckoutScreenState();
}

class _BatchCheckoutScreenState extends State<BatchCheckoutScreen> {
  final List<_BatchSelection> _items = [];
  bool _isSubmitting = false;

  @override
  void dispose() {
    for (final it in _items) {
      it.noteCtrl.dispose();
    }
    super.dispose();
  }

  Future<void> _openComponentPicker() async {
    final inventory = context.read<InventoryProvider>();
    final picked = await showModalBottomSheet<HardwareComponent>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _InventoryPickSheet(components: inventory.components),
    );
    if (picked == null || !mounted) return;

    final existingIdx =
        _items.indexWhere((element) => element.componentId == picked.id);
    setState(() {
      if (existingIdx != -1) {
        final existing = _items[existingIdx];
        if (existing.quantity < picked.availableQuantity) {
          existing.quantity++;
        }
        existing.expanded = true;
      } else {
        _items.add(_BatchSelection(
          componentId: picked.id,
          quantity: picked.availableQuantity > 0 ? 1 : 0,
        ));
      }
    });
  }

  Future<void> _openReviewSheet() async {
    if (_items.isEmpty) return;
    final inventory = context.read<InventoryProvider>();
    final project =
        context.read<ProjectProvider>().getProjectById(widget.projectId);
    if (project == null) return;

    // Pre-validate live availability before showing review
    for (final row in _items) {
      final comp = inventory.getComponentById(row.componentId);
      if (comp == null || row.quantity <= 0 || row.quantity > comp.availableQuantity) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: ObsidianColors.coralTint,
            content: Text(
              comp == null
                  ? 'A selected component no longer exists.'
                  : '${comp.name}: requested ${row.quantity}, only ${comp.availableQuantity} available.',
            ),
          ),
        );
        return;
      }
    }

    final totalUnits = _items.fold<int>(0, (s, r) => s + r.quantity);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.78,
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
                  'Review Checkout',
                  style: ObsidianTypography.sans(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Project: ${project.name}',
                  style: ObsidianTypography.mono(
                    fontSize: 12,
                    color: ObsidianColors.sage,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, idx) {
                      final r = _items[idx];
                      final comp = inventory.getComponentById(r.componentId)!;
                      final after = comp.availableQuantity - r.quantity;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    comp.name,
                                    style: ObsidianTypography.sans(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Remaining after: $after',
                                    style: ObsidianTypography.mono(
                                      fontSize: 10.5,
                                      color: ObsidianColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${r.quantity} unit${r.quantity == 1 ? '' : 's'}',
                              style: ObsidianTypography.mono(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: ObsidianColors.sand,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 18),
                Text(
                  'Total: ${_items.length} component type${_items.length == 1 ? '' : 's'} · $totalUnits physical unit${totalUnits == 1 ? '' : 's'}',
                  style: ObsidianTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ObsidianColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Confirm Checkout'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (confirmed == true && mounted) {
      await _commitBatch();
    }
  }

  Future<void> _commitBatch() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final inventory = context.read<InventoryProvider>();
      final projectProvider = context.read<ProjectProvider>();
      final batchId = const Uuid().v4().substring(0, 8);
      await projectProvider.checkoutBatchParts(
        projectId: widget.projectId,
        items: [
          for (final r in _items)
            BatchCheckoutItem(
              componentId: r.componentId,
              quantity: r.quantity,
              notes: r.noteCtrl.text.trim().isNotEmpty
                  ? r.noteCtrl.text.trim()
                  : null,
            ),
        ],
        inventory: inventory,
        batchId: batchId,
      );
      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Checked out ${_items.fold<int>(0, (s, r) => s + r.quantity)} units across ${_items.length} part type(s).',
            ),
          ),
        );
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
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryProvider>();
    final project =
        context.watch<ProjectProvider>().getProjectById(widget.projectId);
    final totalUnits = _items.fold<int>(0, (s, r) => s + r.quantity);

    return Scaffold(
      backgroundColor: ObsidianColors.canvas,
      body: StudioBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              StudioSubHeader(
                title: 'Checkout Hardware',
                titleFontSize: 22,
                subtitle: project?.name,
                onBack: () => context.pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    ObsidianTokens.pagePaddingH,
                    4,
                    ObsidianTokens.pagePaddingH,
                    24,
                  ),
                  children: [
                    for (var i = 0; i < _items.length; i++) ...[
                      _buildSelectionCard(_items[i], inventory, i),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton.icon(
                      onPressed: _openComponentPicker,
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('Add Component'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${_items.length} component type${_items.length == 1 ? '' : 's'} · $totalUnits unit${totalUnits == 1 ? '' : 's'}',
                  textAlign: TextAlign.center,
                  style: ObsidianTypography.mono(
                    fontSize: 12,
                    color: ObsidianColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed:
                        _items.isEmpty || _isSubmitting ? null : _openReviewSheet,
                    child: const Text('Review Checkout'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionCard(
    _BatchSelection row,
    InventoryProvider inventory,
    int index,
  ) {
    final comp = inventory.getComponentById(row.componentId);
    if (comp == null) return const SizedBox.shrink();
    final invalid = row.quantity <= 0 || row.quantity > comp.availableQuantity;

    return Container(
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: invalid ? ObsidianColors.coral : ObsidianColors.outlineSubtle,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => row.expanded = !row.expanded),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  HardwareIllustration(component: comp, size: 46),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          comp.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ObsidianTypography.sans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Available: ${comp.availableQuantity}',
                          style: ObsidianTypography.mono(
                            fontSize: 11,
                            color: invalid
                                ? ObsidianColors.coral
                                : ObsidianColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '×${row.quantity}',
                    style: ObsidianTypography.mono(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: ObsidianColors.sand,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    row.expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: ObsidianColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (row.expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${comp.sku} · ${AppTypography.formatLocation(comp.physicalLocation)}',
                    style: ObsidianTypography.mono(
                      fontSize: 11,
                      color: ObsidianColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Quantity'),
                      const Spacer(),
                      IconButton(
                        onPressed: row.quantity > 1
                            ? () => setState(() => row.quantity--)
                            : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      Text(
                        '${row.quantity}',
                        style: ObsidianTypography.mono(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: row.quantity < comp.availableQuantity
                            ? () => setState(() => row.quantity++)
                            : null,
                        icon: const Icon(Icons.add_rounded, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: row.noteCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Optional allocation note...',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        setState(() {
                          row.noteCtrl.dispose();
                          _items.removeAt(index);
                        });
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: ObsidianColors.coral,
                      ),
                      label: const Text(
                        'Remove',
                        style: TextStyle(color: ObsidianColors.coral),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BatchSelection {
  final String componentId;
  int quantity;
  bool expanded = false;
  final TextEditingController noteCtrl = TextEditingController();

  _BatchSelection({
    required this.componentId,
    required this.quantity,
  });
}

class _InventoryPickSheet extends StatefulWidget {
  final List<HardwareComponent> components;

  const _InventoryPickSheet({required this.components});

  @override
  State<_InventoryPickSheet> createState() => _InventoryPickSheetState();
}

class _InventoryPickSheetState extends State<_InventoryPickSheet> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = widget.components.where((c) {
      if (c.availableQuantity <= 0) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.sku.toLowerCase().contains(q) ||
          c.physicalLocation.toLowerCase().contains(q);
    }).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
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
          padding: EdgeInsets.fromLTRB(
            18,
            12,
            18,
            12 + MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            children: [
              Text(
                'Add Component',
                style: ObsidianTypography.sans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Search available inventory...',
                  prefixIcon: Icon(Icons.search_rounded, size: 19),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, idx) {
                    final c = filtered[idx];
                    return ListTile(
                      leading: HardwareIllustration(component: c, size: 42),
                      title: Text(c.name),
                      subtitle: Text(
                        '${c.sku} · ${AppTypography.formatLocation(c.physicalLocation)}',
                        style: ObsidianTypography.mono(fontSize: 10.5),
                      ),
                      trailing: Text(
                        '${c.availableQuantity} avail',
                        style: ObsidianTypography.mono(
                          fontSize: 11.5,
                          color: ObsidianColors.sage,
                        ),
                      ),
                      onTap: () => Navigator.pop(context, c),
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
}
