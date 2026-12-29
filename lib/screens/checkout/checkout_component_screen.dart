import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../models/hardware_component.dart';
import '../../providers/inventory_provider.dart';
import '../../providers/project_provider.dart';
import '../../widgets/glass_background.dart';
import '../../widgets/glass_card.dart';

class CheckoutComponentScreen extends StatefulWidget {
  final String? initialComponentId;
  final String? initialProjectId;

  const CheckoutComponentScreen({
    super.key,
    this.initialComponentId,
    this.initialProjectId,
  });

  @override
  State<CheckoutComponentScreen> createState() => _CheckoutComponentScreenState();
}

class _CheckoutComponentScreenState extends State<CheckoutComponentScreen> {
  String? _selectedComponentId;
  String? _selectedProjectId;
  int _checkoutQuantity = 1;
  final _noteController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedComponentId = widget.initialComponentId;
    _selectedProjectId = widget.initialProjectId;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitCheckout() async {
    if (_selectedComponentId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a hardware component to checkout.')),
      );
      return;
    }

    if (_selectedProjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a destination project.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final inventory = context.read<InventoryProvider>();
      final projectProvider = context.read<ProjectProvider>();

      await projectProvider.checkoutPart(
        projectId: _selectedProjectId!,
        componentId: _selectedComponentId!,
        quantity: _checkoutQuantity,
        note: _noteController.text.trim().isNotEmpty
            ? _noteController.text.trim()
            : null,
        inventory: inventory,
      );

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Checked out ${AppTypography.units(_checkoutQuantity)} to project.',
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
    final inventory = context.watch<InventoryProvider>();
    final projectProvider = context.watch<ProjectProvider>();

    final availableComponents =
        inventory.components.where((c) => c.availableQuantity > 0).toList();
    final projects = projectProvider.projects;

    HardwareComponent? selectedComp;
    if (_selectedComponentId != null) {
      selectedComp = inventory.getComponentById(_selectedComponentId!);
    }

    final maxAvailable = selectedComp?.availableQuantity ?? 1;
    if (_checkoutQuantity > maxAvailable) {
      _checkoutQuantity = maxAvailable;
    }
    if (_checkoutQuantity < 1 && maxAvailable > 0) {
      _checkoutQuantity = 1;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout Component'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: GlassBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            // Component Selection / Summary Card
            if (selectedComp != null)
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'HARDWARE COMPONENT',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textTertiary,
                            letterSpacing: 0.6,
                          ),
                        ),
                        if (widget.initialComponentId == null)
                          TextButton(
                            onPressed: () => setState(() => _selectedComponentId = null),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Change'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: selectedComp.category.badgeBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            selectedComp.category.icon,
                            color: selectedComp.category.color,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedComp.name,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AppTypography.formatLocation(selectedComp.physicalLocation)} · ${selectedComp.sku}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.mono(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Available in Vault',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: selectedComp.availableQuantity > 0
                                ? AppColors.successBadge
                                : AppColors.dangerBadge,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            AppTypography.units(selectedComp.availableQuantity),
                            style: AppTypography.tabular(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selectedComp.availableQuantity > 0
                                  ? AppColors.successDark
                                  : AppColors.dangerDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              GlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SELECT HARDWARE COMPONENT',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textTertiary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedComponentId,
                      isExpanded: true,
                      hint: const Text('Choose component to checkout'),
                      items: availableComponents.map((c) {
                        return DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(c.category.icon, size: 16, color: c.category.color),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${c.name} (${c.availableQuantity} avail)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (id) => setState(() => _selectedComponentId = id),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),

            // Destination Project Selection
            GlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DESTINATION PROJECT',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (projects.isEmpty) ...[
                    const Text(
                      'No projects found in EloRack. Create a project first.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => context.push('/project/new'),
                      child: const Text('Create New Project'),
                    ),
                  ] else
                    DropdownButtonFormField<String>(
                      initialValue: _selectedProjectId,
                      isExpanded: true,
                      hint: const Text('Select target project'),
                      items: projects.map((p) {
                        return DropdownMenuItem(
                          value: p.id,
                          child: Row(
                            children: [
                              Icon(p.icon, size: 16, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(p.name, overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (id) => setState(() => _selectedProjectId = id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Quantity Stepper
            GlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'CHECKOUT QUANTITY',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textTertiary,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Text(
                        'Max $maxAvailable',
                        style: AppTypography.tabular(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildStepperButton(
                        icon: Icons.remove_rounded,
                        onPressed: _checkoutQuantity > 1
                            ? () => setState(() => _checkoutQuantity--)
                            : null,
                      ),
                      SizedBox(
                        width: 72,
                        child: Text(
                          '$_checkoutQuantity',
                          textAlign: TextAlign.center,
                          style: AppTypography.tabular(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      _buildStepperButton(
                        icon: Icons.add_rounded,
                        onPressed: _checkoutQuantity < maxAvailable
                            ? () => setState(() => _checkoutQuantity++)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Checkout Notes
            GlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NOTES (OPTIONAL)',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'e.g., For motor controller prototype testing',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting || maxAvailable <= 0 ? null : _submitCheckout,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : const Text('Confirm Checkout'),
              ),
            ),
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
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceMuted,
        foregroundColor: AppColors.textPrimary,
        disabledBackgroundColor: AppColors.surfaceMuted.withValues(alpha: 0.5),
        disabledForegroundColor: AppColors.textTertiary,
        minimumSize: const Size(42, 42),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
    );
  }
}
