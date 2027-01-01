import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../core/widgets/studio_feedback.dart';
import '../core/widgets/studio_selectors.dart';
import '../models/workbench_layout.dart';
import '../providers/inventory_provider.dart';
import '../providers/workbench_provider.dart';

/// Complete Obsidian Studio rack management sheet (R03.1.2.A).
///
/// Supports creating racks, renaming rack codes/labels, deleting empty racks,
/// and safely reassigning components before deleting populated racks.
class RackManagementSheet extends StatefulWidget {
  const RackManagementSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RackManagementSheet(),
    );
  }

  /// Opens the create/edit rack dialog and returns the newly saved [RackLayout].
  static Future<RackLayout?> showCreateOrEditDialog(
    BuildContext context, {
    RackLayout? existing,
  }) {
    return showDialog<RackLayout>(
      context: context,
      useRootNavigator: true,
      builder: (_) => _RackEditorDialog(existing: existing),
    );
  }

  @override
  State<RackManagementSheet> createState() => _RackManagementSheetState();
}

class _RackManagementSheetState extends State<RackManagementSheet> {
  Future<void> _createRack(BuildContext context) async {
    final created = await RackManagementSheet.showCreateOrEditDialog(context);
    if (created != null && context.mounted) {
      StudioFeedback.success(
        context,
        'Created ${created.code} (${created.name}).',
        aboveDock: false,
      );
    }
  }

  Future<void> _editRack(BuildContext context, RackLayout rack) async {
    final updated = await RackManagementSheet.showCreateOrEditDialog(
      context,
      existing: rack,
    );
    if (updated != null && context.mounted) {
      StudioFeedback.success(
        context,
        'Updated ${updated.code} (${updated.name}).',
        aboveDock: false,
      );
    }
  }

  Future<void> _deleteRack(
    BuildContext context,
    RackLayout rack,
    int componentCount,
    List<RackLayout> allRacks,
  ) async {
    final workbench = context.read<WorkbenchProvider>();
    final inventory = context.read<InventoryProvider>();

    if (componentCount == 0) {
      final ok = await StudioConfirmDialog.show(
        context,
        title: 'Delete ${rack.code}?',
        message: 'This rack "${rack.name}" is empty and will be removed from the workbench.',
        confirmLabel: 'Delete Rack',
        destructive: true,
        icon: Icons.delete_outline_rounded,
      );
      if (ok) {
        await workbench.deleteRack(rack.rackId);
        if (context.mounted) {
          StudioFeedback.info(context, 'Deleted ${rack.code}.', aboveDock: false);
        }
      }
      return;
    }

    final targets = allRacks.where((r) => r.rackId != rack.rackId).toList();
    if (targets.isEmpty) {
      StudioFeedback.warning(
        context,
        'Create another rack first before removing ${rack.code}.',
        aboveDock: false,
      );
      return;
    }

    final targetId = await StudioSelectSheet.show<String>(
      context,
      title: 'Reassign $componentCount Component${componentCount == 1 ? '' : 's'}',
      subtitle: 'Choose a destination rack before deleting ${rack.code} (${rack.name}).',
      options: targets
          .map((t) => StudioOption(
                value: t.rackId,
                label: '${t.code} — ${t.name}',
                icon: Icons.view_in_ar_outlined,
                color: ObsidianColors.sand,
              ))
          .toList(),
    );
    if (targetId == null || !context.mounted) return;

    final moved = await inventory.reassignRack(
      oldRackId: rack.rackId,
      newRackId: targetId,
    );
    await workbench.deleteRack(rack.rackId);
    final dest = targets.firstWhere((t) => t.rackId == targetId);
    if (context.mounted) {
      StudioFeedback.success(
        context,
        'Moved $moved item(s) to ${dest.code} and deleted ${rack.code}.',
        aboveDock: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final workbench = context.watch<WorkbenchProvider>();
    final inventory = context.watch<InventoryProvider>();
    final racks = workbench.resolveRacksForComponents(inventory.components);
    racks.sort((a, b) => a.code.compareTo(b.code));

    final counts = <String, int>{};
    for (final c in inventory.components) {
      final rid = c.effectiveRackId;
      counts[rid] = (counts[rid] ?? 0) + 1;
    }

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.80,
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
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manage Racks',
                          style: ObsidianTypography.sans(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${racks.length} physical storage rack${racks.length == 1 ? '' : 's'}',
                          style: ObsidianTypography.mono(
                            fontSize: 11,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _createRack(context),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 38),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('New Rack'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: racks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final r = racks[idx];
                    final count = counts[r.rackId] ?? 0;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(13, 11, 8, 11),
                      decoration: BoxDecoration(
                        color: ObsidianColors.surfaceSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ObsidianColors.outlineSubtle),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: ObsidianColors.sandTint,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ObsidianColors.sandBorder,
                              ),
                            ),
                            child: const Icon(
                              Icons.view_in_ar_outlined,
                              size: 18,
                              color: ObsidianColors.sand,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      r.code,
                                      style: ObsidianTypography.mono(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: ObsidianColors.sand,
                                      ),
                                    ),
                                    if (r.isPinned) ...[
                                      const SizedBox(width: 6),
                                      const Icon(
                                        Icons.push_pin_rounded,
                                        size: 12,
                                        color: ObsidianColors.amber,
                                      ),
                                    ],
                                  ],
                                ),
                                Text(
                                  r.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ObsidianTypography.sans(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: ObsidianColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  count == 0
                                      ? 'Empty rack'
                                      : '$count component${count == 1 ? '' : 's'}',
                                  style: ObsidianTypography.mono(
                                    fontSize: 10.5,
                                    color: ObsidianColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Rename rack',
                            onPressed: () => _editRack(context, r),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: ObsidianColors.textSecondary,
                            ),
                          ),
                          IconButton(
                            tooltip: count == 0
                                ? 'Delete empty rack'
                                : 'Reassign & delete rack',
                            onPressed: () =>
                                _deleteRack(context, r, count, racks),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: ObsidianColors.coral,
                            ),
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
}

class _RackEditorDialog extends StatefulWidget {
  final RackLayout? existing;

  const _RackEditorDialog({this.existing});

  @override
  State<_RackEditorDialog> createState() => _RackEditorDialogState();
}

class _RackEditorDialogState extends State<_RackEditorDialog> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final wb = context.read<WorkbenchProvider>();
    _codeCtrl = TextEditingController(
      text: widget.existing?.code ?? wb.nextAvailableRackCode(),
    );
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final code = _codeCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    if (code.isEmpty || name.isEmpty) {
      setState(() => _error = 'Enter both rack identifier and name.');
      return;
    }
    final workbench = context.read<WorkbenchProvider>();
    if (workbench.isRackCodeTaken(code, excludeRackId: widget.existing?.rackId)) {
      setState(() => _error = 'Rack identifier "$code" is already in use.');
      return;
    }
    _saving = true;
    try {
      RackLayout saved;
      if (widget.existing != null) {
        await workbench.updateRackMeta(
          widget.existing!.rackId,
          code: code,
          name: name,
        );
        saved = widget.existing!.copyWith(code: code, name: name);
      } else {
        saved = await workbench.createRack(code: code, name: name);
      }
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      _saving = false;
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Dialog(
      backgroundColor: ObsidianColors.surfacePrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: ObsidianColors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isEdit ? 'Edit Rack' : 'New Storage Rack',
              style: ObsidianTypography.sans(
                fontSize: 18.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _codeCtrl,
              decoration: const InputDecoration(
                labelText: 'Rack Identifier',
                hintText: 'e.g. Rack E',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              autofocus: !isEdit,
              decoration: const InputDecoration(
                labelText: 'Rack Name',
                hintText: 'e.g. Displays, Passives, Optoelectronics',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: ObsidianTypography.sans(
                  fontSize: 12,
                  color: ObsidianColors.coral,
                ),
              ),
            ],
            const SizedBox(height: 18),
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
                    onPressed: _submit,
                    child: Text(isEdit ? 'Save' : 'Create Rack'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
