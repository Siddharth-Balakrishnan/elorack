import 'package:flutter/material.dart';
import '../core/theme/obsidian_colors.dart';
import '../core/theme/obsidian_typography.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const StatusBadge({
    super.key,
    required this.label,
    required this.textColor,
    required this.backgroundColor,
    this.borderColor,
    this.icon,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  });

  factory StatusBadge.stock({
    required int availableQuantity,
    required int lowStockThreshold,
  }) {
    if (availableQuantity <= 0) {
      return const StatusBadge(
        label: 'Out of Stock',
        textColor: ObsidianColors.coral,
        backgroundColor: ObsidianColors.coralTint,
        borderColor: Color(0x55ED9279),
      );
    } else if (availableQuantity <= lowStockThreshold) {
      return const StatusBadge(
        label: 'Low Stock',
        textColor: ObsidianColors.amber,
        backgroundColor: ObsidianColors.amberTint,
        borderColor: Color(0x55E9B46F),
      );
    } else {
      return const StatusBadge(
        label: 'In Stock',
        textColor: ObsidianColors.sage,
        backgroundColor: ObsidianColors.sageTint,
        borderColor: Color(0x55A6C49D),
      );
    }
  }

  factory StatusBadge.success(String text, {IconData? icon}) => StatusBadge(
        label: text,
        textColor: ObsidianColors.sage,
        backgroundColor: ObsidianColors.sageTint,
        borderColor: const Color(0x55A6C49D),
        icon: icon,
      );

  factory StatusBadge.warning(String text, {IconData? icon}) => StatusBadge(
        label: text,
        textColor: ObsidianColors.amber,
        backgroundColor: ObsidianColors.amberTint,
        borderColor: const Color(0x55E9B46F),
        icon: icon,
      );

  factory StatusBadge.danger(String text, {IconData? icon}) => StatusBadge(
        label: text,
        textColor: ObsidianColors.coral,
        backgroundColor: ObsidianColors.coralTint,
        borderColor: const Color(0x55ED9279),
        icon: icon,
      );

  factory StatusBadge.neutral(String text, {IconData? icon}) => StatusBadge(
        label: text,
        textColor: ObsidianColors.textSecondary,
        backgroundColor: ObsidianColors.surfaceElevated,
        borderColor: ObsidianColors.outline,
        icon: icon,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: borderColor != null
            ? Border.all(color: borderColor!, width: 1)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: ObsidianTypography.sans(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: textColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}
