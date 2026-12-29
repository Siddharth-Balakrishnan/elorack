import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_typography.dart';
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
              'Returned ${AppTypography.units(_returnQty)} of ${widget.component.name} to EloRack.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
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
    final location = AppTypography.formatLocation(widget.component.physicalLocation);

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppColors.trackInactive,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),

              // Sheet Header
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.component.category.badgeBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      widget.component.category.icon,
                      color: widget.component.category.color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Return Component',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        Text(
                          'From ${widget.project.name}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),
              const Divider(height: 1),

              // Part metadata section (flattened, no nested card)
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
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$location · ${widget.component.sku}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.mono(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'Allocated',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textTertiary,
                          ),
                        ),
                        Text(
                          AppTypography.units(widget.allocatedQuantity),
                          style: AppTypography.tabular(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // Stepper section (flattened)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quantity to return',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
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
                              width: 52,
                              child: Text(
                                '$_returnQty',
                                textAlign: TextAlign.center,
                                style: AppTypography.tabular(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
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
                            ? 'Full return — removes allocation from this project.'
                            : 'Partial return — ${AppTypography.units(remaining)} will remain in project.',
                        style: TextStyle(
                          fontSize: 12,
                          color: remaining == 0
                              ? AppColors.success
                              : AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1),
              const SizedBox(height: 14),

              // Return Note Input (inherits unified filled InputDecorationTheme)
              TextField(
                controller: _noteController,
                decoration: const InputDecoration(
                  hintText: 'Optional return note (e.g. testing complete)',
                ),
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 18),

              // Submit Button
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitReturn,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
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
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceMuted,
        foregroundColor: AppColors.textPrimary,
        disabledBackgroundColor: AppColors.surfaceMuted.withValues(alpha: 0.5),
        disabledForegroundColor: AppColors.textTertiary,
        minimumSize: const Size(38, 38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
