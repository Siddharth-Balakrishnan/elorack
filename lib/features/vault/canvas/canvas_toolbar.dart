import 'package:flutter/material.dart';
import '../../../core/theme/obsidian_colors.dart';

/// Compact slim vertical floating toolbar shown at the lower-right of the Vault canvas.
class CanvasToolbar extends StatelessWidget {
  final bool isArrangeMode;
  final bool showConnections;
  final VoidCallback onToggleArrangeMode;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFitToView;
  final VoidCallback onToggleConnections;

  const CanvasToolbar({
    super.key,
    required this.isArrangeMode,
    required this.showConnections,
    required this.onToggleArrangeMode,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFitToView,
    required this.onToggleConnections,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: ObsidianColors.surfacePrimary.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: ObsidianColors.outline, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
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
          _buildButton(
            icon: showConnections ? Icons.hub_rounded : Icons.hub_outlined,
            tooltip: showConnections
                ? 'Hide project connections'
                : 'Show project connections',
            isActive: showConnections,
            activeColor: ObsidianColors.sand,
            onTap: onToggleConnections,
          ),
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
            icon: Icons.fit_screen_outlined,
            tooltip: 'Fit workbench to view',
            onTap: onFitToView,
          ),
        ],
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
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.symmetric(vertical: 1),
          decoration: BoxDecoration(
            color: isActive
                ? activeColor.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isActive ? activeColor : ObsidianColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
