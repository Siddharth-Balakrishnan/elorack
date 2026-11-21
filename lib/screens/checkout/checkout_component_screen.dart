import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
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
            backgroundColor: AppColors.textPrimary,
            content: Text(
              'Successfully checked out $_checkoutQuantity unit(s) to project.',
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

    // Ensure valid quantity
    final maxAvailable = selectedComp?.availableQuantity ?? 1;
    if (_checkoutQuantity > maxAvailable) {
      _checkoutQuantity = maxAvailable;
    }
    if (_checkoutQuantity < 1 && maxAvailable > 0) {
      _checkoutQuantity = 1;
    }

    return GlassBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Checkout Component'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => context.pop(),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            // Component Selection / Summary Card
            if (selectedComp != null) ...[
              GlassCard(
                borderRadius: 20,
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
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                            letterSpacing: 0.6,
                          ),
                        ),
                        if (widget.initialComponentId == null)
                          TextButton(
                            onPressed: () => setState(() => _selectedComponentId = null),
                            child: const Text('Change'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: selectedComp.category.badgeBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            selectedComp.category.icon,
                            color: selectedComp.category.color,
                            size: 24,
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
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${selectedComp.physicalLocation} • SKU: ${selectedComp.sku}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Available in EloRack:',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.successBadge,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${selectedComp.availableQuantity} units',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.successDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else ...[
              GlassCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SELECT HARDWARE COMPONENT',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedComponentId,
                      hint: const Text('Choose component to checkout'),
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      items: availableComponents.map((c) {
                        return DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(c.category.icon, size: 16, color: c.category.color),
                              const SizedBox(width: 8),
                              Text('${c.name} (${c.availableQuantity} avail)'),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (id) => setState(() => _selectedComponentId = id),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // Destination Project Selection
            GlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DESTINATION PROJECT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (projects.isEmpty) ...[
                    const Text(
                      'No projects found in EloRack. Create a project first.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () => context.push('/project/new'),
                      child: const Text('Create New Project'),
                    ),
                  ] else ...[
                    DropdownButtonFormField<String>(
                      initialValue: _selectedProjectId,
                      hint: const Text('Select target project'),
                      decoration: const InputDecoration(border: OutlineInputBorder()),
                      items: projects.map((p) {
                        return DropdownMenuItem(
                          value: p.id,
                          child: Row(
                            children: [
                              Icon(p.icon, size: 16, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Text(p.name),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: (id) => setState(() => _selectedProjectId = id),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Quantity to Checkout Stepper
            GlassCard(
              borderRadius: 20,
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
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          letterSpacing: 0.6,
                        ),
                      ),
                      Text(
                        'Maximum: $maxAvailable units',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: _checkoutQuantity > 1
                            ? () => setState(() => _checkoutQuantity--)
                            : null,
                        icon: const Icon(Icons.remove_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 8),
                        child: Text(
                          '$_checkoutQuantity',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: _checkoutQuantity < maxAvailable
                            ? () => setState(() => _checkoutQuantity++)
                            : null,
                        icon: const Icon(Icons.add_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Checkout Notes
            GlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CHECKOUT NOTES (OPTIONAL)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'e.g., For motor controller prototype testing',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomSheet: Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.background.withValues(alpha: 0.95),
          child: SafeArea(
            top: false,
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting || maxAvailable <= 0 ? null : _submitCheckout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: _isSubmitting
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'Confirm Checkout',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
