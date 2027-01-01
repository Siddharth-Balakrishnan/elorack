import 'package:flutter/material.dart';
import '../theme/obsidian_colors.dart';
import '../theme/obsidian_tokens.dart';
import '../theme/obsidian_typography.dart';

/// Floating rounded charcoal capsule navigation dock matching the Obsidian Studio
/// references:
/// - Vault (0) & Projects (1): warm-sand active treatment
/// - Scan (2) & Settings (3): muted-sage active treatment
class StudioNavigationDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  const StudioNavigationDock({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, ObsidianTokens.dockBottomMargin),
        height: ObsidianTokens.dockHeight,
        decoration: BoxDecoration(
          color: ObsidianColors.dockSurface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(ObsidianTokens.rDock),
          border: Border.all(
            color: ObsidianColors.outline.withValues(alpha: 0.85),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            _buildItem(
              index: 0,
              label: 'Vault',
              icon: Icons.inventory_2_outlined,
              activeIcon: Icons.inventory_2_rounded,
              useSage: false,
            ),
            _buildItem(
              index: 1,
              label: 'Projects',
              icon: Icons.folder_outlined,
              activeIcon: Icons.folder_rounded,
              useSage: false,
            ),
            _buildItem(
              index: 2,
              label: 'Scan',
              icon: Icons.center_focus_weak_rounded,
              activeIcon: Icons.center_focus_strong_rounded,
              useSage: true,
            ),
            _buildItem(
              index: 3,
              label: 'Settings',
              icon: Icons.settings_outlined,
              activeIcon: Icons.settings_rounded,
              useSage: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required bool useSage,
  }) {
    final isSelected = currentIndex == index;
    final activeBg = useSage
        ? ObsidianColors.sageTint.withValues(alpha: 0.95)
        : ObsidianColors.sandTint.withValues(alpha: 0.95);
    final activeFg = useSage ? ObsidianColors.sage : ObsidianColors.sand;

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Semantics(
          button: true,
          selected: isSelected,
          label: label,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => onTabSelected(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: isSelected ? activeBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSelected ? activeIcon : icon,
                      size: 22,
                      color: isSelected
                          ? activeFg
                          : ObsidianColors.textSecondary.withValues(alpha: 0.85),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ObsidianTypography.sans(
                        fontSize: 11.5,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? activeFg
                            : ObsidianColors.textSecondary.withValues(alpha: 0.9),
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
