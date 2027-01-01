import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';

enum CheckoutMode { single, batch }

/// Compact chooser sheet opened from Project Profile's "Checkout Part" CTA (R03 §11.1).
class CheckoutModeSheet extends StatelessWidget {
  final String projectName;

  const CheckoutModeSheet({
    super.key,
    required this.projectName,
  });

  static Future<CheckoutMode?> show(
    BuildContext context, {
    required String projectName,
  }) {
    return showModalBottomSheet<CheckoutMode>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CheckoutModeSheet(projectName: projectName),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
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
                'Checkout Hardware',
                style: ObsidianTypography.sans(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                projectName,
                style: ObsidianTypography.mono(
                  fontSize: 12,
                  color: ObsidianColors.sage,
                ),
              ),
              const SizedBox(height: 14),
              _optionTile(
                context,
                icon: Icons.memory_rounded,
                title: 'Single Component',
                subtitle: 'Allocate one component type',
                onTap: () => Navigator.pop(context, CheckoutMode.single),
              ),
              const SizedBox(height: 10),
              _optionTile(
                context,
                icon: Icons.checklist_rounded,
                title: 'Multiple Components',
                subtitle: 'Build a selection of hardware',
                accent: ObsidianColors.sand,
                onTap: () => Navigator.pop(context, CheckoutMode.batch),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _optionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color accent = ObsidianColors.sage,
  }) {
    return Material(
      color: ObsidianColors.surfaceSecondary,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ObsidianColors.outline),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: ObsidianTypography.sans(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: ObsidianTypography.sans(
                        fontSize: 12,
                        color: ObsidianColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: ObsidianColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
