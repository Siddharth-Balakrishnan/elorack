import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/assets/hardware_illustration.dart';
import '../core/constants/app_typography.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';
import '../models/hardware_component.dart';
import '../models/hardware_project.dart';
import '../providers/inventory_provider.dart';
import '../providers/project_provider.dart';

class ReturnPartSheet extends StatefulWidget {
  final HardwareComponent component;
  final HardwareProject project;
  final int allocatedQuantity;

  const ReturnPartSheet({
    super.key,
    required this.component,
    required this.project,
    required this.allocatedQuantity,
  });

  static Future<void> show(
    BuildContext context, {
    required HardwareComponent component,
    required HardwareProject project,
    required int allocatedQuantity,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ReturnPartSheet(
        component: component,
        project: project,
        allocatedQuantity: allocatedQuantity,
      ),
    );
  }

  @override
  State<ReturnPartSheet> createState() => _ReturnPartSheetState();
}

class _ReturnPartSheetState extends State<ReturnPartSheet> {
  late int _returnQty;
  final _noteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _returnQty = widget.allocatedQuantity;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitReturn() async {
    setState(() => _isSubmitting = true);
    try {
      final projectProvider = context.read<ProjectProvider>();
      final inventoryProvider = context.read<InventoryProvider>();

      await projectProvider.returnPart(
        projectId: widget.project.id,
        componentId: widget.component.id,
        quantity: _returnQty,
        note: _noteController.text.trim().isNotEmpty
            ? _noteController.text.trim()
            : null,
        inventory: inventoryProvider,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Returned ${AppTypography.units(_returnQty)} of ${widget.component.name} to Vault.',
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
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final remaining = widget.allocatedQuantity - _returnQty;
    final location =
        AppTypography.formatLocation(widget.component.physicalLocation);

    return Container(
      decoration: const BoxDecoration(
        color: ObsidianColors.surfacePrimary,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(
          top: BorderSide(color: ObsidianColors.outline, width: 1),
          left: BorderSide(color: ObsidianColors.outline, width: 1),
          right: BorderSide(color: ObsidianColors.outline, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  HardwareIllustration(component: widget.component, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Return Component',
                          style: ObsidianTypography.sans(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: ObsidianColors.textPrimary,
                          ),
                        ),
                        Text(
                          'From ${widget.project.name}',
                          style: ObsidianTypography.sans(
                            fontSize: 12.5,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: ObsidianColors.outlineSubtle),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.component.name,
                            style: ObsidianTypography.sans(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: ObsidianColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$location · ${widget.component.sku}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ObsidianTypography.mono(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Held',
                          style: ObsidianTypography.sans(
                            fontSize: 11,
                            color: ObsidianColors.textMuted,
                          ),
                        ),
                        Text(
                          AppTypography.units(widget.allocatedQuantity),
                          style: ObsidianTypography.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: ObsidianColors.sand,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: ObsidianColors.outlineSubtle),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Quantity to return',
                          style: ObsidianTypography.sans(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: ObsidianColors.textSecondary,
                          ),
                        ),
                        Row(
                          children: [
                            _buildStepperButton(
                              icon: Icons.remove_rounded,
                              onPressed: _returnQty > 1
                                  ? () => setState(() => _returnQty--)
                                  : null,
                            ),
                            SizedBox(
                              width: 54,
                              child: Text(
                                '$_returnQty',
                                textAlign: TextAlign.center,
                                style: ObsidianTypography.mono(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: ObsidianColors.textPrimary,
                                ),
                              ),
                            ),
                            _buildStepperButton(
                              icon: Icons.add_rounded,
                              onPressed: _returnQty < widget.allocatedQuantity
                                  ? () => setState(() => _returnQty++)
                                  : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        remaining == 0
                            ? 'Full return — removes active allocation link.'
                            : 'Partial return — ${AppTypography.units(remaining)} stay allocated.',
                        style: ObsidianTypography.sans(
                          fontSize: 12,
                          color: remaining == 0
                              ? ObsidianColors.sage
                              : ObsidianColors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  hintText: 'Optional return note (e.g. testing complete)',
                ),
                style: ObsidianTypography.sans(fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitReturn,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: ObsidianColors.textPrimary,
                          ),
                        )
                      : Text(
                          'Return ${AppTypography.units(_returnQty)} to Vault',
                        ),
                ),
              ),
            ],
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
      icon: Icon(icon, size: 19),
      style: IconButton.styleFrom(
        backgroundColor: ObsidianColors.surfaceSecondary,
        foregroundColor: ObsidianColors.textPrimary,
        disabledBackgroundColor: ObsidianColors.surfaceSecondary.withValues(alpha: 0.4),
        disabledForegroundColor: ObsidianColors.textMuted,
        side: const BorderSide(color: ObsidianColors.outline, width: 1),
        minimumSize: const Size(42, 42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
