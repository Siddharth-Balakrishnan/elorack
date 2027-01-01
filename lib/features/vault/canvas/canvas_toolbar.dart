import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';

/// Collapsible floating canvas tool palette + independent Fit/Focus button (R03 §6).
///
/// Collapsed state keeps canvas unobstructed with just two compact buttons:
/// - Expandable tools capsule (tune/sliders icon)
/// - Independent Focus / Fit-to-view button
class CanvasToolbar extends StatelessWidget {
  final bool isExpanded;
  final bool isArrangeMode;
  final bool showConnections;
  final bool showProjects;
  final VoidCallback onToggleExpanded;
  final VoidCallback onToggleArrangeMode;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFitToView;
  final VoidCallback onToggleConnections;
  final VoidCallback? onToggleProjects;
  final VoidCallback? onManageRacks;

  const CanvasToolbar({
    super.key,
    required this.isExpanded,
    required this.isArrangeMode,
    required this.showConnections,
    this.showProjects = true,
    required this.onToggleExpanded,
    required this.onToggleArrangeMode,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFitToView,
    required this.onToggleConnections,
    this.onToggleProjects,
    this.onManageRacks,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 180),
          crossFadeState: isExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          firstChild: _singleCapsuleButton(
            icon: Icons.tune_rounded,
            tooltip: 'Open canvas tools',
            isActive: isArrangeMode,
            onTap: onToggleExpanded,
          ),
          secondChild: Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: ObsidianColors.surfacePrimary.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: ObsidianColors.outline, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.42),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildButton(
                  icon: isArrangeMode
                      ? Icons.open_with_rounded
                      : Icons.near_me_outlined,
                  tooltip: isArrangeMode
                      ? 'Arrange mode ON (tap to browse)'
                      : 'Browse mode (tap to arrange layout)',
                  isActive: isArrangeMode,
                  onTap: onToggleArrangeMode,
                ),
                _buildDivider(),
                if (onToggleProjects != null) ...[
                  _buildButton(
                    icon: showProjects
                        ? Icons.folder_outlined
                        : Icons.folder_off_outlined,
                    tooltip: showProjects
                        ? 'Hide projects on canvas'
                        : 'Show projects on canvas',
                    isActive: showProjects,
                    activeColor: ObsidianColors.sage,
                    onTap: onToggleProjects!,
                  ),
                ],
                _buildButton(
                  icon: showConnections ? Icons.hub_rounded : Icons.hub_outlined,
                  tooltip: showConnections
                      ? 'Hide project connections'
                      : 'Show project connections',
                  isActive: showConnections,
                  activeColor: ObsidianColors.sand,
                  onTap: onToggleConnections,
                ),
                if (onManageRacks != null) ...[
                  _buildDivider(),
                  _buildButton(
                    icon: Icons.view_in_ar_outlined,
                    tooltip: 'Manage racks',
                    onTap: onManageRacks!,
                  ),
                ],
                _buildDivider(),
                _buildButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom in',
                  onTap: onZoomIn,
                ),
                _buildButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom out',
                  onTap: onZoomOut,
                ),
                _buildDivider(),
                _buildButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  tooltip: 'Collapse tools',
                  onTap: onToggleExpanded,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        // Independent Focus / Fit-to-view button always reachable
        _singleCapsuleButton(
          icon: Icons.center_focus_strong_rounded,
          tooltip: 'Focus workbench',
          onTap: onFitToView,
        ),
      ],
    );
  }

  Widget _singleCapsuleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary.withValues(alpha: 0.94),
        shape: BoxShape.circle,
        border: Border.all(
          color: isActive ? ObsidianColors.sageBorder : ObsidianColors.outline,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Semantics(
        button: true,
        label: tooltip,
        child: Tooltip(
          message: tooltip,
          child: Material(
            color: isActive ? ObsidianColors.sageTint : Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(
                child: Icon(
                  icon,
                  size: 20,
                  color: isActive
                      ? ObsidianColors.sage
                      : ObsidianColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() => Container(
        width: 22,
        height: 1,
        margin: const EdgeInsets.symmetric(vertical: 3),
        color: ObsidianColors.outlineSubtle,
      );

  Widget _buildButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
    Color activeColor = ObsidianColors.sage,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: isActive
                  ? activeColor.withValues(alpha: 0.16)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 19,
              color: isActive ? activeColor : ObsidianColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
