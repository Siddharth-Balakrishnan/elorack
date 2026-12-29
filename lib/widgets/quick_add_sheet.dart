import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Clean 2-option modal sheet triggered by the central bottom-nav '+' button.
class QuickAddSheet extends StatelessWidget {
  final VoidCallback onAddComponent;
  final VoidCallback onAddProject;

  const QuickAddSheet({
    super.key,
    required this.onAddComponent,
    required this.onAddProject,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onAddComponent,
    required VoidCallback onAddProject,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => QuickAddSheet(
        onAddComponent: () {
          Navigator.pop(ctx);
          onAddComponent();
        },
        onAddProject: () {
          Navigator.pop(ctx);
          onAddProject();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: AppColors.trackInactive,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                'Quick Add',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              _buildOption(
                icon: Icons.memory_rounded,
                title: 'Add Component',
                subtitle: 'Catalog a new part with SKU, bin, and specs',
                onTap: onAddComponent,
              ),
              const Divider(height: 1),
              _buildOption(
                icon: Icons.folder_outlined,
                title: 'New Project',
                subtitle: 'Start a hardware build to track allocations',
                onTap: onAddProject,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSubtitle,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textTertiary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
