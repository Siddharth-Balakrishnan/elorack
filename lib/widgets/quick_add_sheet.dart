import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';

/// Concise Obsidian Studio Quick Add bottom sheet triggered by the header '+' button.
class QuickAddSheet extends StatelessWidget {
  final VoidCallback onAddComponent;
  final VoidCallback onAddProject;
  final VoidCallback? onNewOrder;
  final VoidCallback? onNewRack;

  const QuickAddSheet({
    super.key,
    required this.onAddComponent,
    required this.onAddProject,
    this.onNewOrder,
    this.onNewRack,
  });

  static Future<void> show(
    BuildContext context, {
    required VoidCallback onAddComponent,
    required VoidCallback onAddProject,
    VoidCallback? onNewOrder,
    VoidCallback? onNewRack,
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
        onNewOrder: onNewOrder != null
            ? () {
                Navigator.pop(ctx);
                onNewOrder();
              }
            : null,
        onNewRack: onNewRack != null
            ? () {
                Navigator.pop(ctx);
                onNewRack();
              }
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: ObsidianColors.outlineStrong,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Text(
                'Quick Add',
                style: ObsidianTypography.sans(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: ObsidianColors.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 12),
              _buildOption(
                icon: Icons.memory_rounded,
                tint: ObsidianColors.sageTint,
                iconColor: ObsidianColors.sage,
                title: 'Add Component',
                subtitle: 'Catalog a new part with SKU, bin, and specs',
                onTap: onAddComponent,
              ),
              const Divider(height: 1, color: ObsidianColors.outlineSubtle),
              _buildOption(
                icon: Icons.folder_outlined,
                tint: ObsidianColors.sandTint,
                iconColor: ObsidianColors.sand,
                title: 'New Project',
                subtitle: 'Start a hardware build to track allocations',
                onTap: onAddProject,
              ),
              if (onNewOrder != null) ...[
                const Divider(height: 1, color: ObsidianColors.outlineSubtle),
                _buildOption(
                  icon: Icons.local_shipping_outlined,
                  tint: ObsidianColors.amberTint,
                  iconColor: ObsidianColors.amber,
                  title: 'New Order / Purchase',
                  subtitle: 'Track incoming deliveries or record offline buys',
                  onTap: onNewOrder!,
                ),
              ],
              if (onNewRack != null) ...[
                const Divider(height: 1, color: ObsidianColors.outlineSubtle),
                _buildOption(
                  icon: Icons.view_in_ar_outlined,
                  tint: ObsidianColors.sandTint,
                  iconColor: ObsidianColors.sand,
                  title: 'New Rack / Manage Racks',
                  subtitle: 'Create, rename, or reorganize physical racks',
                  onTap: onNewRack!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption({
    required IconData icon,
    required Color tint,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: iconColor.withValues(alpha: 0.25),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: ObsidianTypography.sans(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: ObsidianColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: ObsidianTypography.sans(
                      fontSize: 12.5,
                      color: ObsidianColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: ObsidianColors.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
